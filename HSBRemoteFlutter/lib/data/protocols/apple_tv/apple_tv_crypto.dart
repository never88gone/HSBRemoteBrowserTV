import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'apple_tv_wire.dart';
import 'srp_client.dart';

/// 持久化配对凭证（对应 Swift `PairingCredentials`）
class AppleTVPairingCredentials {
  const AppleTVPairingCredentials({
    required this.clientId,
    required this.ltsk,
    required this.ltpk,
    required this.deviceLtpk,
    required this.deviceId,
  });

  final String clientId;
  final Uint8List ltsk; // Ed25519 32-byte seed
  final Uint8List ltpk; // Ed25519 32-byte public key
  final Uint8List deviceLtpk;
  final String deviceId;

  Map<String, dynamic> toJson() => {
    'clientId': clientId,
    'ltsk': base64Encode(ltsk),
    'ltpk': base64Encode(ltpk),
    'deviceLtpk': base64Encode(deviceLtpk),
    'deviceId': deviceId,
  };

  factory AppleTVPairingCredentials.fromJson(Map<String, dynamic> json) =>
      AppleTVPairingCredentials(
        clientId: json['clientId'] as String,
        ltsk: base64Decode(json['ltsk'] as String),
        ltpk: base64Decode(json['ltpk'] as String),
        deviceLtpk: base64Decode(json['deviceLtpk'] as String),
        deviceId: json['deviceId'] as String,
      );
}

Uint8List noncePadded12(String label) {
  final raw = utf8.encode(label);
  final out = Uint8List(12);
  out.setRange(12 - raw.length, 12, raw);
  return out;
}

bool constantTimeEquals(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

Future<SecretKey> _hkdfSha512({
  required List<int> ikm,
  required List<int> salt,
  required List<int> info,
  int length = 32,
}) async {
  final hkdf = Hkdf(hmac: Hmac.sha512(), outputLength: length);
  return hkdf.deriveKey(
    secretKey: SecretKey(ikm),
    nonce: salt,
    info: info,
  );
}

/// Companion 加密帧传输层（ChaCha20-Poly1305 + 4 字节帧头 AAD）
class EncryptedFrameTransport {
  SecretKey? _encryptKey;
  SecretKey? _decryptKey;
  int _sendNonce = 0;
  int _recvNonce = 0;
  final Chacha20 _cipher = Chacha20.poly1305Aead();

  bool get isReady => _encryptKey != null && _decryptKey != null;

  void installSessionKeys({
    required SecretKey encryptKey,
    required SecretKey decryptKey,
  }) {
    _encryptKey = encryptKey;
    _decryptKey = decryptKey;
    _sendNonce = 0;
    _recvNonce = 0;
  }

  void reset() {
    _encryptKey = null;
    _decryptKey = null;
    _sendNonce = 0;
    _recvNonce = 0;
  }

  Future<Uint8List> seal(Uint8List plaintext) async {
    final key = _encryptKey;
    if (key == null) throw StateError('EncryptedFrameTransport not ready');
    final nonce = _leNonce(_sendNonce++);
    final payloadLen = plaintext.length + 16;
    final aad = _aadHeader(payloadLen);
    final box = await _cipher.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
      aad: aad,
    );
    final out = Uint8List(box.cipherText.length + box.mac.bytes.length);
    out.setRange(0, box.cipherText.length, box.cipherText);
    out.setRange(box.cipherText.length, out.length, box.mac.bytes);
    return out;
  }

  Future<Uint8List> open(Uint8List payload) async {
    final key = _decryptKey;
    if (key == null) throw StateError('EncryptedFrameTransport not ready');
    if (payload.length <= 16) {
      throw const FormatException('Encrypted frame too short');
    }
    final nonce = _leNonce(_recvNonce++);
    final aad = _aadHeader(payload.length);
    final cipherLen = payload.length - 16;
    final box = SecretBox(
      Uint8List.sublistView(payload, 0, cipherLen),
      nonce: nonce,
      mac: Mac(Uint8List.sublistView(payload, cipherLen)),
    );
    final plain = await _cipher.decrypt(box, secretKey: key, aad: aad);
    return Uint8List.fromList(plain);
  }

  Uint8List _leNonce(int counter) {
    final out = Uint8List(12);
    final bd = ByteData.view(out.buffer);
    bd.setUint64(0, counter, Endian.little);
    return out;
  }

  Uint8List _aadHeader(int payloadLength) => Uint8List.fromList([
    CompanionFrameType.eOpack.value,
    (payloadLength >> 16) & 0xFF,
    (payloadLength >> 8) & 0xFF,
    payloadLength & 0xFF,
  ]);
}

/// HAP Pair-Setup M1–M6 状态机（移植自 `HAPPairing.swift`）
class HapPairSetupSession {
  HapPairSetupSession({required this.clientId, this.displayName = 'Tanghulu Remote'});

  final String clientId;
  final String displayName;
  final SrpClient _srp = SrpClient();
  final Ed25519 _ed25519 = Ed25519();
  final Chacha20 _cipher = Chacha20.poly1305Aead();

  SrpSessionResult? _srpResult;
  SecretKey? _encryptKey;
  SimpleKeyPair? _ltKeyPair;
  AppleTVPairingCredentials? credentials;

  Uint8List buildM1() => TLV8Codec.encode([
    (TLV8Tag.method.value, Uint8List.fromList([0x00])),
    (TLV8Tag.state.value, Uint8List.fromList([0x01])),
  ]);

  Future<Uint8List> processM2(Uint8List tlvData, {required String pin}) async {
    final tlv = TLV8Codec.decode(tlvData);
    _checkError(tlv);
    final salt = tlv[TLV8Tag.salt.value];
    final bPub = tlv[TLV8Tag.publicKey.value];
    if (salt == null || bPub == null) {
      throw const FormatException('Pair-Setup M2 missing salt/publicKey');
    }
    final res = _srp.computeSession(
      salt: salt,
      serverPublicKey: bPub,
      pin: pin.trim(),
    );
    _srpResult = res;
    _encryptKey = await _hkdfSha512(
      ikm: res.sessionKeyK,
      salt: utf8.encode('Pair-Setup-Encrypt-Salt'),
      info: utf8.encode('Pair-Setup-Encrypt-Info'),
    );
    return TLV8Codec.encode([
      (TLV8Tag.state.value, Uint8List.fromList([0x03])),
      (TLV8Tag.publicKey.value, _srp.publicKeyBytes),
      (TLV8Tag.proof.value, res.clientProofM1),
    ]);
  }

  Future<Uint8List> processM4(Uint8List tlvData) async {
    final tlv = TLV8Codec.decode(tlvData);
    _checkError(tlv);
    final serverProof = tlv[TLV8Tag.proof.value];
    final res = _srpResult;
    final encKey = _encryptKey;
    if (serverProof == null || res == null || encKey == null) {
      throw const FormatException('Pair-Setup M4 invalid state');
    }
    if (!constantTimeEquals(serverProof, res.expectedServerProofM2)) {
      throw StateError('Apple TV PIN 配对校验失败（M4 proof mismatch）');
    }

    final keyPair = await _ed25519.newKeyPair();
    _ltKeyPair = keyPair;
    final ltpk = Uint8List.fromList((await keyPair.extractPublicKey()).bytes);
    final signKey = await _hkdfSha512(
      ikm: res.sessionKeyK,
      salt: utf8.encode('Pair-Setup-Controller-Sign-Salt'),
      info: utf8.encode('Pair-Setup-Controller-Sign-Info'),
    );
    final signKeyBytes = Uint8List.fromList(await signKey.extractBytes());
    final idBytes = Uint8List.fromList(utf8.encode(clientId));

    final deviceInfo = BytesBuilder(copy: false)
      ..add(signKeyBytes)
      ..add(idBytes)
      ..add(ltpk);
    final sig = await _ed25519.sign(deviceInfo.toBytes(), keyPair: keyPair);

    final inner = TLV8Codec.encode([
      (TLV8Tag.identifier.value, idBytes),
      (TLV8Tag.publicKey.value, ltpk),
      (TLV8Tag.signature.value, Uint8List.fromList(sig.bytes)),
      (
        TLV8Tag.name.value,
        OpackCodec.pack(<String, Object?>{'name': displayName}),
      ),
    ]);
    final box = await _cipher.encrypt(
      inner,
      secretKey: encKey,
      nonce: noncePadded12('PS-Msg05'),
    );
    final encPayload = Uint8List(box.cipherText.length + box.mac.bytes.length)
      ..setRange(0, box.cipherText.length, box.cipherText)
      ..setRange(box.cipherText.length, box.cipherText.length + 16, box.mac.bytes);

    return TLV8Codec.encode([
      (TLV8Tag.state.value, Uint8List.fromList([0x05])),
      (TLV8Tag.encryptedData.value, encPayload),
    ]);
  }

  Future<AppleTVPairingCredentials> processM6(Uint8List tlvData) async {
    final tlv = TLV8Codec.decode(tlvData);
    _checkError(tlv);
    final encData = tlv[TLV8Tag.encryptedData.value];
    final key = _encryptKey;
    final keyPair = _ltKeyPair;
    if (encData == null || encData.length <= 16 || key == null || keyPair == null) {
      throw const FormatException('Pair-Setup M6 invalid payload');
    }
    final cipherLen = encData.length - 16;
    final plain = await _cipher.decrypt(
      SecretBox(
        Uint8List.sublistView(encData, 0, cipherLen),
        nonce: noncePadded12('PS-Msg06'),
        mac: Mac(Uint8List.sublistView(encData, cipherLen)),
      ),
      secretKey: key,
    );
    final inner = TLV8Codec.decode(Uint8List.fromList(plain));
    final atvId = inner[TLV8Tag.identifier.value];
    final atvLtpk = inner[TLV8Tag.publicKey.value];
    if (atvId == null || atvLtpk == null) {
      throw const FormatException('Pair-Setup M6 missing ATV identity');
    }
    final seed = Uint8List.fromList(await keyPair.extractPrivateKeyBytes());
    final ltpk = Uint8List.fromList((await keyPair.extractPublicKey()).bytes);
    final creds = AppleTVPairingCredentials(
      clientId: clientId,
      ltsk: seed,
      ltpk: ltpk,
      deviceLtpk: atvLtpk,
      deviceId: utf8.decode(atvId, allowMalformed: true),
    );
    credentials = creds;
    return creds;
  }

  void _checkError(Map<int, Uint8List> tlv) {
    final err = tlv[TLV8Tag.error.value];
    if (err != null && err.isNotEmpty) {
      throw StateError('Apple TV Pair-Setup error code: 0x${err.first.toRadixString(16)}');
    }
  }
}

/// Companion Pair-Verify M1–M4（移植自 `CompanionPairVerify.swift`）
class CompanionPairVerifySession {
  CompanionPairVerifySession({required this.credentials});

  final AppleTVPairingCredentials credentials;
  final X25519 _x25519 = X25519();
  final Ed25519 _ed25519 = Ed25519();
  final Chacha20 _cipher = Chacha20.poly1305Aead();

  SimpleKeyPair? _ephemeralKeyPair;
  SecretKey? sessionEncryptKey;
  SecretKey? sessionDecryptKey;

  Future<Uint8List> buildM1() async {
    final kp = await _x25519.newKeyPair();
    _ephemeralKeyPair = kp;
    final pk = Uint8List.fromList((await kp.extractPublicKey()).bytes);
    return TLV8Codec.encode([
      (TLV8Tag.state.value, Uint8List.fromList([0x01])),
      (TLV8Tag.publicKey.value, pk),
    ]);
  }

  Future<Uint8List> processM2(Uint8List tlvData) async {
    final tlv = TLV8Codec.decode(tlvData);
    final err = tlv[TLV8Tag.error.value];
    if (err != null && err.isNotEmpty) {
      throw StateError('Apple TV Pair-Verify M2 error: 0x${err.first.toRadixString(16)}');
    }
    final atvPubBytes = tlv[TLV8Tag.publicKey.value];
    final encData = tlv[TLV8Tag.encryptedData.value];
    final eph = _ephemeralKeyPair;
    if (atvPubBytes == null || encData == null || encData.length <= 16 || eph == null) {
      throw const FormatException('Pair-Verify M2 invalid payload');
    }

    final shared = await _x25519.sharedSecretKey(
      keyPair: eph,
      remotePublicKey: SimplePublicKey(atvPubBytes, type: KeyPairType.x25519),
    );
    final sharedBytes = await shared.extractBytes();

    final verifyKey = await _hkdfSha512(
      ikm: sharedBytes,
      salt: utf8.encode('Pair-Verify-Encrypt-Salt'),
      info: utf8.encode('Pair-Verify-Encrypt-Info'),
    );

    // 验证解密 M2 载荷
    final cipherLen = encData.length - 16;
    await _cipher.decrypt(
      SecretBox(
        Uint8List.sublistView(encData, 0, cipherLen),
        nonce: noncePadded12('PV-Msg02'),
        mac: Mac(Uint8List.sublistView(encData, cipherLen)),
      ),
      secretKey: verifyKey,
    );

    // 签发 M3 客户端身份证明
    final ourEphPk = Uint8List.fromList((await eph.extractPublicKey()).bytes);
    final idBytes = Uint8List.fromList(utf8.encode(credentials.clientId));
    final ourInfo = BytesBuilder(copy: false)
      ..add(ourEphPk)
      ..add(idBytes)
      ..add(atvPubBytes);
    final signKeyPair = await _ed25519.newKeyPairFromSeed(credentials.ltsk);
    final sig = await _ed25519.sign(ourInfo.toBytes(), keyPair: signKeyPair);

    final innerOut = TLV8Codec.encode([
      (TLV8Tag.identifier.value, idBytes),
      (TLV8Tag.signature.value, Uint8List.fromList(sig.bytes)),
    ]);
    final box = await _cipher.encrypt(
      innerOut,
      secretKey: verifyKey,
      nonce: noncePadded12('PV-Msg03'),
    );
    final encOut = Uint8List(box.cipherText.length + 16)
      ..setRange(0, box.cipherText.length, box.cipherText)
      ..setRange(box.cipherText.length, box.cipherText.length + 16, box.mac.bytes);

    // 派生 Companion 双向加密会话密钥（空 salt + ClientEncrypt-main / ServerEncrypt-main）
    sessionEncryptKey = await _hkdfSha512(
      ikm: sharedBytes,
      salt: const [],
      info: utf8.encode('ClientEncrypt-main'),
    );
    sessionDecryptKey = await _hkdfSha512(
      ikm: sharedBytes,
      salt: const [],
      info: utf8.encode('ServerEncrypt-main'),
    );

    return TLV8Codec.encode([
      (TLV8Tag.state.value, Uint8List.fromList([0x03])),
      (TLV8Tag.encryptedData.value, encOut),
    ]);
  }

  void verifyM4(Uint8List tlvData) {
    final tlv = TLV8Codec.decode(tlvData);
    final err = tlv[TLV8Tag.error.value];
    if (err != null && err.isNotEmpty) {
      throw StateError('Apple TV Pair-Verify M4 error: 0x${err.first.toRadixString(16)}');
    }
  }
}
