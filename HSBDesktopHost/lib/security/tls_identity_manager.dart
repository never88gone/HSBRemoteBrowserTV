import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;

class TlsIdentityBundle {
  final SecurityContext securityContext;
  final String certPem;
  final String keyPem;
  final Uint8List certDer;
  final String certSha256Hex;

  const TlsIdentityBundle({
    required this.securityContext,
    required this.certPem,
    required this.keyPem,
    required this.certDer,
    required this.certSha256Hex,
  });
}

/// 纯 Dart 零第三方依赖生成并持久化 ECDSA P-256 (secp256r1) 自签名 X.509 v3 证书与 PKCS#8 私钥，
/// 确保 macOS 与 Windows 使用同一套一致的 TLS 加密证书及 SHA-256 指纹校验。
class TlsIdentityManager {
  static const _certFileName = 'desktop_host_cert.pem';
  static const _keyFileName = 'desktop_host_key.pem';

  static Future<TlsIdentityBundle> loadOrCreate({
    required Directory storageDir,
    String commonName = 'com.never88gone.thlbrowserios',
  }) async {
    if (!await storageDir.exists()) {
      await storageDir.create(recursive: true);
    }

    final certFile = File('${storageDir.path}${Platform.pathSeparator}$_certFileName');
    final keyFile = File('${storageDir.path}${Platform.pathSeparator}$_keyFileName');

    if (await certFile.exists() && await keyFile.exists()) {
      try {
        final certPem = await certFile.readAsString();
        final keyPem = await keyFile.readAsString();
        final certDer = _decodePemBody(certPem, 'CERTIFICATE');
        final ctx = SecurityContext()
          ..useCertificateChainBytes(utf8.encode(certPem))
          ..usePrivateKeyBytes(utf8.encode(keyPem));
        final fp = sha256.convert(certDer).toString();
        return TlsIdentityBundle(
          securityContext: ctx,
          certPem: certPem,
          keyPem: keyPem,
          certDer: certDer,
          certSha256Hex: fp,
        );
      } catch (_) {
        // 如果证书损坏则重新生成
      }
    }

    final generated = generateSelfSignedP256(commonName: commonName);
    await certFile.writeAsString(generated.certPem, flush: true);
    await keyFile.writeAsString(generated.keyPem, flush: true);
    return generated;
  }

  static TlsIdentityBundle generateSelfSignedP256({
    String commonName = 'com.never88gone.thlbrowserios',
  }) {
    final secureRandom = _buildFortunaRandom();
    final domainParams = pc.ECCurve_secp256r1();
    final keyGen = pc.ECKeyGenerator()
      ..init(pc.ParametersWithRandom(pc.ECKeyGeneratorParameters(domainParams), secureRandom));

    final pair = keyGen.generateKeyPair();
    final priv = pair.privateKey as pc.ECPrivateKey;
    final pub = pair.publicKey as pc.ECPublicKey;

    final pkcs8Der = _encodeEcPrivateKeyPkcs8(priv, pub);
    final keyPem = _wrapPem('PRIVATE KEY', pkcs8Der);

    final certDer = _buildSelfSignedX509CertDer(
      commonName: commonName,
      privateKey: priv,
      publicKey: pub,
      secureRandom: secureRandom,
    );
    final certPem = _wrapPem('CERTIFICATE', certDer);
    final fp = sha256.convert(certDer).toString();

    final ctx = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(certPem))
      ..usePrivateKeyBytes(utf8.encode(keyPem));

    return TlsIdentityBundle(
      securityContext: ctx,
      certPem: certPem,
      keyPem: keyPem,
      certDer: certDer,
      certSha256Hex: fp,
    );
  }

  static pc.FortunaRandom _buildFortunaRandom() {
    final random = pc.FortunaRandom();
    final rng = Random.secure();
    final seeds = Uint8List(32);
    for (var i = 0; i < seeds.length; i++) {
      seeds[i] = rng.nextInt(256);
    }
    random.seed(pc.KeyParameter(seeds));
    return random;
  }

  static Uint8List _encodeEcPrivateKeyPkcs8(pc.ECPrivateKey priv, pc.ECPublicKey pub) {
    // SEC1 ECPrivateKey ::= SEQUENCE {
    //   version INTEGER (1),
    //   privateKey OCTET STRING (32 bytes big-endian),
    //   publicKey [1] EXPLICIT BIT STRING (0x04 || X || Y)
    // }
    final dBytes = _bigIntToFixedBytes(priv.d!, 32);
    final pubBytes = pub.Q!.getEncoded(false);

    // PrivateKeyInfo ::= SEQUENCE {
    //   version INTEGER (0),
    //   algorithm SEQUENCE { OID 1.2.840.10045.2.1 (ecPublicKey), OID 1.2.840.10045.3.1.7 (prime256v1) },
    //   privateKey OCTET STRING (SEC1 ECPrivateKey)
    // }
    final ecPubKeyOid = _derOid([1, 2, 840, 10045, 2, 1]);
    final p256Oid = _derOid([1, 2, 840, 10045, 3, 1, 7]);
    final algId = _derSequence([...ecPubKeyOid, ...p256Oid]);

    final sec1Body = _derSequence([
      ..._derIntegerBytes([0x01]),
      ..._derOctetString(dBytes),
      ..._derTlv(0xA1, _derBitString(pubBytes)),
    ]);

    return Uint8List.fromList(_derSequence([
      ..._derIntegerBytes([0x00]),
      ...algId,
      ..._derOctetString(sec1Body),
    ]));
  }

  static Uint8List _buildSelfSignedX509CertDer({
    required String commonName,
    required pc.ECPrivateKey privateKey,
    required pc.ECPublicKey publicKey,
    required pc.SecureRandom secureRandom,
  }) {
    // 1. Version v3 (2)
    final version = _derTlv(0xA0, _derIntegerBytes([0x02]));

    // 2. Random positive 8-byte serial number
    final rng = Random.secure();
    final serial = Uint8List.fromList(List.generate(8, (_) => rng.nextInt(256)));
    serial[0] = (serial[0] & 0x7F) | 0x01;
    final serialDer = _derIntegerBytes(serial);

    // 3. Signature AlgorithmIdentifier: ecdsa-with-SHA256 (1.2.840.10045.4.3.2)
    final sigAlgId = _derSequence(_derOid([1, 2, 840, 10045, 4, 3, 2]));

    // 4. Issuer & Subject Name: CN = commonName
    final cnOid = _derOid([2, 5, 4, 3]);
    final cnVal = _derTlv(0x0C, utf8.encode(commonName)); // UTF8String
    final rdnSet = _derTlv(0x31, _derSequence([...cnOid, ...cnVal]));
    final x509Name = _derSequence(rdnSet);

    // 5. Validity: now - 1d .. now + 10y
    final now = DateTime.now().toUtc();
    final notBefore = now.subtract(const Duration(days: 1));
    final notAfter = DateTime.utc(now.year + 10, now.month, now.day, now.hour, now.minute, now.second);
    final validity = _derSequence([
      ..._derX509Time(notBefore),
      ..._derX509Time(notAfter),
    ]);

    // 6. SubjectPublicKeyInfo
    final ecPubKeyOid = _derOid([1, 2, 840, 10045, 2, 1]);
    final p256Oid = _derOid([1, 2, 840, 10045, 3, 1, 7]);
    final spkiAlg = _derSequence([...ecPubKeyOid, ...p256Oid]);
    final spki = _derSequence([...spkiAlg, ..._derBitString(publicKey.Q!.getEncoded(false))]);

    // 7. Extensions [3] EXPLICIT: BasicConstraints (CA:FALSE) + ExtendedKeyUsage (serverAuth)
    final bcOid = _derOid([2, 5, 29, 19]);
    final bcExt = _derSequence([...bcOid, ..._derOctetString(_derSequence([]))]);

    final ekuOid = _derOid([2, 5, 29, 37]);
    final serverAuthOid = _derOid([1, 3, 6, 1, 5, 5, 7, 3, 1]);
    final ekuExt = _derSequence([...ekuOid, ..._derOctetString(_derSequence(serverAuthOid))]);

    final extensions = _derTlv(0xA3, _derSequence([...bcExt, ...ekuExt]));

    final tbsCertificate = Uint8List.fromList(_derSequence([
      ...version,
      ...serialDer,
      ...sigAlgId,
      ...x509Name,
      ...validity,
      ...x509Name,
      ...spki,
      ...extensions,
    ]));

    // Sign TBSCertificate with ECDSA-SHA256
    final signer = pc.ECDSASigner(pc.SHA256Digest(), null)
      ..init(true, pc.ParametersWithRandom(pc.PrivateKeyParameter<pc.ECPrivateKey>(privateKey), secureRandom));
    final sig = signer.generateSignature(tbsCertificate) as pc.ECSignature;

    final sigDer = _derSequence([
      ..._derPositiveBigInt(sig.r),
      ..._derPositiveBigInt(sig.s),
    ]);

    return Uint8List.fromList(_derSequence([
      ...tbsCertificate,
      ...sigAlgId,
      ..._derBitString(sigDer),
    ]));
  }

  static String _wrapPem(String label, List<int> der) {
    final b64 = base64.encode(der);
    final sb = StringBuffer('-----BEGIN $label-----\n');
    for (var i = 0; i < b64.length; i += 64) {
      final end = min(i + 64, b64.length);
      sb.writeln(b64.substring(i, end));
    }
    sb.writeln('-----END $label-----');
    return sb.toString();
  }

  static Uint8List _decodePemBody(String pem, String label) {
    final cleaned = pem
        .replaceAll('-----BEGIN $label-----', '')
        .replaceAll('-----END $label-----', '')
        .replaceAll(RegExp(r'\s+'), '');
    return Uint8List.fromList(base64.decode(cleaned));
  }

  static List<int> _bigIntToFixedBytes(BigInt value, int length) {
    final bytes = List<int>.filled(length, 0);
    var v = value;
    for (var i = length - 1; i >= 0; i--) {
      bytes[i] = (v & BigInt.from(0xFF)).toInt();
      v = v >> 8;
    }
    return bytes;
  }

  static List<int> _derPositiveBigInt(BigInt value) {
    if (value == BigInt.zero) return _derIntegerBytes([0x00]);
    final out = <int>[];
    var v = value;
    while (v > BigInt.zero) {
      out.insert(0, (v & BigInt.from(0xFF)).toInt());
      v = v >> 8;
    }
    if ((out.first & 0x80) != 0) {
      out.insert(0, 0x00);
    }
    return _derTlv(0x02, out);
  }

  static List<int> _derIntegerBytes(List<int> unsignedBytes) {
    final bytes = List<int>.from(unsignedBytes);
    if (bytes.isEmpty) {
      bytes.add(0x00);
    } else if ((bytes.first & 0x80) != 0) {
      bytes.insert(0, 0x00);
    }
    return _derTlv(0x02, bytes);
  }

  static List<int> _derSequence(List<int> content) => _derTlv(0x30, content);
  static List<int> _derOctetString(List<int> content) => _derTlv(0x04, content);

  static List<int> _derBitString(List<int> content) {
    return _derTlv(0x03, [0x00, ...content]);
  }

  static List<int> _derOid(List<int> arcs) {
    assert(arcs.length >= 2);
    final body = <int>[arcs[0] * 40 + arcs[1]];
    for (var i = 2; i < arcs.length; i++) {
      var val = arcs[i];
      if (val == 0) {
        body.add(0);
        continue;
      }
      final tmp = <int>[];
      while (val > 0) {
        tmp.insert(0, val & 0x7F);
        val >>= 7;
      }
      for (var j = 0; j < tmp.length - 1; j++) {
        tmp[j] |= 0x80;
      }
      body.addAll(tmp);
    }
    return _derTlv(0x06, body);
  }

  static List<int> _derX509Time(DateTime utc) {
    String two(int n) => n.toString().padLeft(2, '0');
    if (utc.year < 2050) {
      final s = '${two(utc.year % 100)}${two(utc.month)}${two(utc.day)}${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
      return _derTlv(0x17, utf8.encode(s));
    } else {
      final s = '${utc.year}${two(utc.month)}${two(utc.day)}${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
      return _derTlv(0x18, utf8.encode(s));
    }
  }

  static List<int> _derTlv(int tag, List<int> content) {
    final len = content.length;
    final header = <int>[tag];
    if (len < 0x80) {
      header.add(len);
    } else {
      final lenBytes = <int>[];
      var v = len;
      while (v > 0) {
        lenBytes.insert(0, v & 0xFF);
        v >>= 8;
      }
      header.add(0x80 | lenBytes.length);
      header.addAll(lenBytes);
    }
    return [...header, ...content];
  }
}
