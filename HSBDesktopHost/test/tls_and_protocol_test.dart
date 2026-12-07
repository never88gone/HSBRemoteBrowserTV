import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_desktop_host/security/tls_identity_manager.dart';

void main() {
  test('Generated ECDSA P-256 X.509 cert completes real TLS handshake', () async {
    final bundle = TlsIdentityManager.generateSelfSignedP256();
    expect(bundle.certPem, contains('BEGIN CERTIFICATE'));
    expect(bundle.keyPem, contains('BEGIN PRIVATE KEY'));
    expect(bundle.certSha256Hex.length, 64);

    final server = await SecureServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
      bundle.securityContext,
    );

    String? clientSeenFingerprint;
    server.listen((socket) {
      socket.write('OK\n');
      socket.close();
    });

    final client = await SecureSocket.connect(
      InternetAddress.loopbackIPv4,
      server.port,
      onBadCertificate: (cert) {
        clientSeenFingerprint = sha256.convert(cert.der).toString();
        return clientSeenFingerprint == bundle.certSha256Hex;
      },
    );

    final data = await client.first;
    expect(String.fromCharCodes(data).trim(), 'OK');
    expect(clientSeenFingerprint, bundle.certSha256Hex);

    await client.close();
    await server.close();
  });
}
