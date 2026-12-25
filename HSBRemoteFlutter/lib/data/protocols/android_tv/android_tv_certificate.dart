import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;

import '../../services/storage_service.dart';

class AndroidTVClientIdentity {
  const AndroidTVClientIdentity({
    required this.securityContext,
    required this.certDer,
    required this.certPem,
    required this.keyPem,
  });

  final SecurityContext securityContext;
  final Uint8List certDer;
  final String certPem;
  final String keyPem;
}

/// 纯 Dart 生成并管理 Android TV Remote v2 客户端 RSA-2048 自签名 X.509 v3 证书、
/// 提取 X.509 RSA 公钥模数指数，以及计算 Google Polo 协议 SHA-256 配对 Secret。
class AndroidTVCertificateManager {
  AndroidTVCertificateManager({StorageService? storage})
    : _storage = storage ?? StorageService();

  static const _certStorageKey = '_client_cert_pem_v1';
  static const _keyStorageKey = '_client_key_pem_v1';

  final StorageService _storage;
  AndroidTVClientIdentity? _cached;

  Future<AndroidTVClientIdentity> loadOrCreateClientIdentity() async {
    if (_cached != null) return _cached!;

    final saved = await _storage.loadAndroidPairedRecord('__identity__');
    if (saved != null &&
        saved[_certStorageKey] is String &&
        saved[_keyStorageKey] is String) {
      try {
        final certPem = saved[_certStorageKey] as String;
        final keyPem = saved[_keyStorageKey] as String;
        final certDer = _decodePem(certPem);
        final ctx = SecurityContext(withTrustedRoots: true)
          ..useCertificateChainBytes(utf8.encode(certPem))
          ..usePrivateKeyBytes(utf8.encode(keyPem));
        final id = AndroidTVClientIdentity(
          securityContext: ctx,
          certDer: certDer,
          certPem: certPem,
          keyPem: keyPem,
        );
        _cached = id;
        return id;
      } catch (_) {}
    }

    final generated = generateSelfSignedRsa2048(commonName: 'atvremote');
    await _storage.saveAndroidPairedRecord('__identity__', {
      _certStorageKey: generated.certPem,
      _keyStorageKey: generated.keyPem,
    });
    _cached = generated;
    return generated;
  }

  /// 生成 RSA-2048 自签名 X.509 v3 DER 证书与 PKCS#8 私钥
  static AndroidTVClientIdentity generateSelfSignedRsa2048({
    String commonName = 'atvremote',
  }) {
    final secureRandom = _buildFortunaRandom();
    final keyGen = pc.RSAKeyGenerator()
      ..init(
        pc.ParametersWithRandom(
          pc.RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64),
          secureRandom,
        ),
      );
    final pair = keyGen.generateKeyPair();
    final priv = pair.privateKey as pc.RSAPrivateKey;
    final pub = pair.publicKey as pc.RSAPublicKey;

    final pkcs8Der = _encodeRsaPrivateKeyPkcs8(priv);
    final keyPem = _wrapPem('PRIVATE KEY', pkcs8Der);

    final certDer = _buildSelfSignedX509Der(
      commonName: commonName,
      privateKey: priv,
      publicKey: pub,
    );
    final certPem = _wrapPem('CERTIFICATE', certDer);

    final ctx = SecurityContext(withTrustedRoots: true)
      ..useCertificateChainBytes(utf8.encode(certPem))
      ..usePrivateKeyBytes(utf8.encode(keyPem));

    return AndroidTVClientIdentity(
      securityContext: ctx,
      certDer: certDer,
      certPem: certPem,
      keyPem: keyPem,
    );
  }

  /// 按 Google Polo 协议计算配对校验 Secret：
  /// SHA256(clientMod + clientExp + serverMod + serverExp + hexBytes(pin[2..6]))
  /// 校验 hash[0] == byte(pin[0..2])
  static Uint8List computePairingSecret({
    required Uint8List clientCertDer,
    required Uint8List serverCertDer,
    required String pinCode,
  }) {
    final clean = pinCode.trim().toUpperCase();
    if (clean.length != 6) {
      throw const FormatException('请输入电视屏幕上显示的 6 位十六进制配对码');
    }
    final checkByte = int.tryParse(clean.substring(0, 2), radix: 16);
    final b1 = int.tryParse(clean.substring(2, 4), radix: 16);
    final b2 = int.tryParse(clean.substring(4, 6), radix: 16);
    if (checkByte == null || b1 == null || b2 == null) {
      throw const FormatException('配对码格式非法（需为 6 位十六进制字符）');
    }

    final (cMod, cExp) = extractRsaModulusAndExponent(clientCertDer);
    final (sMod, sExp) = extractRsaModulusAndExponent(serverCertDer);

    final hasher = BytesBuilder(copy: false)
      ..add(cMod)
      ..add(cExp)
      ..add(sMod)
      ..add(sExp)
      ..addByte(b1)
      ..addByte(b2);
    final digest = Uint8List.fromList(sha256.convert(hasher.toBytes()).bytes);
    if (digest[0] != checkByte) {
      throw const FormatException('配对码校验失败，请重新核对电视屏幕上的 6 位配对码');
    }
    return digest;
  }

  /// 从 X.509 DER 证书中解析 RSA 公钥模数与指数（去掉前导符号 0x00）
  static (Uint8List, Uint8List) extractRsaModulusAndExponent(
    Uint8List certDer,
  ) {
    final cert = _readTlv(certDer, 0);
    final tbs = _readTlv(certDer, cert.valueOffset);
    var cursor = tbs.valueOffset;
    var node = _readTlv(certDer, cursor);
    // 可选 [0] EXPLICIT version
    if (node.tag == 0xA0) {
      cursor = node.endOffset;
      node = _readTlv(certDer, cursor);
    }
    // 跳过 serialNumber, signature, issuer, validity, subject
    for (var i = 0; i < 5; i++) {
      cursor = node.endOffset;
      node = _readTlv(certDer, cursor);
    }
    // subjectPublicKeyInfo
    final spki = node;
    final spkiAlg = _readTlv(certDer, spki.valueOffset);
    final bitString = _readTlv(certDer, spkiAlg.endOffset);
    // BIT STRING 首字节是 unusedBits (0x00)
    final rsaPubSeq = _readTlv(certDer, bitString.valueOffset + 1);
    final modNode = _readTlv(certDer, rsaPubSeq.valueOffset);
    final expNode = _readTlv(certDer, modNode.endOffset);

    return (
      _stripLeadingZero(
        Uint8List.sublistView(certDer, modNode.valueOffset, modNode.endOffset),
      ),
      _stripLeadingZero(
        Uint8List.sublistView(certDer, expNode.valueOffset, expNode.endOffset),
      ),
    );
  }

  static Uint8List _stripLeadingZero(Uint8List bytes) {
    var start = 0;
    while (start < bytes.length - 1 && bytes[start] == 0) {
      start++;
    }
    return Uint8List.fromList(bytes.sublist(start));
  }

  static _Asn1Node _readTlv(Uint8List data, int offset) {
    final tag = data[offset++];
    var len = data[offset++];
    if ((len & 0x80) != 0) {
      final count = len & 0x7F;
      len = 0;
      for (var i = 0; i < count; i++) {
        len = (len << 8) | data[offset++];
      }
    }
    return _Asn1Node(tag: tag, valueOffset: offset, endOffset: offset + len);
  }

  static pc.FortunaRandom _buildFortunaRandom() {
    final random = pc.FortunaRandom();
    final rng = Random.secure();
    final seed = Uint8List(32);
    for (var i = 0; i < 32; i++) {
      seed[i] = rng.nextInt(256);
    }
    random.seed(pc.KeyParameter(seed));
    return random;
  }

  static Uint8List _encodeRsaPrivateKeyPkcs8(pc.RSAPrivateKey priv) {
    final rsaKey = _derSequence([
      _derInteger(BigInt.zero),
      _derInteger(priv.modulus!),
      _derInteger(priv.publicExponent!),
      _derInteger(priv.privateExponent!),
      _derInteger(priv.p!),
      _derInteger(priv.q!),
      _derInteger(priv.privateExponent! % (priv.p! - BigInt.one)),
      _derInteger(priv.privateExponent! % (priv.q! - BigInt.one)),
      _derInteger(priv.q!.modInverse(priv.p!)),
    ]);
    final algId = _derSequence([
      _derOid([1, 2, 840, 113549, 1, 1, 1]), // rsaEncryption
      Uint8List.fromList([0x05, 0x00]),
    ]);
    return _derSequence([
      _derInteger(BigInt.zero),
      algId,
      _derOctetString(rsaKey),
    ]);
  }

  static Uint8List _buildSelfSignedX509Der({
    required String commonName,
    required pc.RSAPrivateKey privateKey,
    required pc.RSAPublicKey publicKey,
  }) {
    final rsaAlg = _derSequence([
      _derOid([1, 2, 840, 113549, 1, 1, 1]),
      Uint8List.fromList([0x05, 0x00]),
    ]);
    final sha256RsaAlg = _derSequence([
      _derOid([1, 2, 840, 113549, 1, 1, 11]), // sha256WithRSAEncryption
      Uint8List.fromList([0x05, 0x00]),
    ]);
    final dn = _derSequence([
      _derSet([
        _derSequence([
          _derOid([2, 5, 4, 3]), // CN
          _derUtf8String(commonName),
        ]),
      ]),
    ]);
    final now = DateTime.now().toUtc().subtract(const Duration(days: 1));
    final expiry = now.add(const Duration(days: 3650));
    final validity = _derSequence([
      _derUtcTime(now),
      _derUtcTime(expiry),
    ]);
    final pubKeySeq = _derSequence([
      _derInteger(publicKey.modulus!),
      _derInteger(publicKey.exponent!),
    ]);
    final spki = _derSequence([
      rsaAlg,
      _derBitString(pubKeySeq),
    ]);
    final serial = BigInt.from(DateTime.now().millisecondsSinceEpoch);
    final tbs = _derSequence([
      _derExplicit(0, _derInteger(BigInt.from(2))), // v3
      _derInteger(serial),
      sha256RsaAlg,
      dn,
      validity,
      dn,
      spki,
    ]);

    final signer = pc.Signer('SHA-256/RSA')
      ..init(true, pc.PrivateKeyParameter<pc.RSAPrivateKey>(privateKey));
    final sig = signer.generateSignature(tbs) as pc.RSASignature;

    return _derSequence([
      tbs,
      sha256RsaAlg,
      _derBitString(sig.bytes),
    ]);
  }

  static Uint8List _derTag(int tag, Uint8List content) {
    final out = BytesBuilder(copy: false)..addByte(tag);
    final len = content.length;
    if (len < 0x80) {
      out.addByte(len);
    } else {
      final lenBytes = <int>[];
      var l = len;
      while (l > 0) {
        lenBytes.insert(0, l & 0xFF);
        l >>= 8;
      }
      out
        ..addByte(0x80 | lenBytes.length)
        ..add(lenBytes);
    }
    out.add(content);
    return out.toBytes();
  }

  static Uint8List _derSequence(List<Uint8List> items) {
    final b = BytesBuilder(copy: false);
    for (final item in items) {
      b.add(item);
    }
    return _derTag(0x30, b.toBytes());
  }

  static Uint8List _derSet(List<Uint8List> items) {
    final b = BytesBuilder(copy: false);
    for (final item in items) {
      b.add(item);
    }
    return _derTag(0x31, b.toBytes());
  }

  static Uint8List _derExplicit(int tagNo, Uint8List content) =>
      _derTag(0xA0 | tagNo, content);

  static Uint8List _derOctetString(Uint8List data) => _derTag(0x04, data);

  static Uint8List _derBitString(Uint8List data) {
    final out = Uint8List(data.length + 1);
    out[0] = 0x00;
    out.setRange(1, out.length, data);
    return _derTag(0x03, out);
  }

  static Uint8List _derUtf8String(String s) =>
      _derTag(0x0C, Uint8List.fromList(utf8.encode(s)));

  static Uint8List _derUtcTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    final s =
        '${two(dt.year % 100)}${two(dt.month)}${two(dt.day)}${two(dt.hour)}${two(dt.minute)}${two(dt.second)}Z';
    return _derTag(0x17, Uint8List.fromList(ascii.encode(s)));
  }

  static Uint8List _derInteger(BigInt value) {
    if (value == BigInt.zero) return Uint8List.fromList([0x02, 0x01, 0x00]);
    var v = value;
    final bytes = <int>[];
    while (v > BigInt.zero) {
      bytes.insert(0, (v & BigInt.from(0xFF)).toInt());
      v >>= 8;
    }
    if ((bytes.first & 0x80) != 0) bytes.insert(0, 0x00);
    return _derTag(0x02, Uint8List.fromList(bytes));
  }

  static Uint8List _derOid(List<int> arcs) {
    final out = BytesBuilder(copy: false)
      ..addByte(arcs[0] * 40 + arcs[1]);
    for (var i = 2; i < arcs.length; i++) {
      var v = arcs[i];
      final enc = <int>[v & 0x7F];
      v >>= 7;
      while (v > 0) {
        enc.insert(0, (v & 0x7F) | 0x80);
        v >>= 7;
      }
      out.add(enc);
    }
    return _derTag(0x06, out.toBytes());
  }

  static String _wrapPem(String label, Uint8List der) {
    final b64 = base64Encode(der);
    final lines = <String>[];
    for (var i = 0; i < b64.length; i += 64) {
      lines.add(b64.substring(i, min(i + 64, b64.length)));
    }
    return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----\n';
  }

  static Uint8List _decodePem(String pem) {
    final clean = pem
        .replaceAll(RegExp(r'-----BEGIN [^-]+-----'), '')
        .replaceAll(RegExp(r'-----END [^-]+-----'), '')
        .replaceAll(RegExp(r'\s+'), '');
    return base64Decode(clean);
  }
}

class _Asn1Node {
  const _Asn1Node({
    required this.tag,
    required this.valueOffset,
    required this.endOffset,
  });

  final int tag;
  final int valueOffset;
  final int endOffset;
}
