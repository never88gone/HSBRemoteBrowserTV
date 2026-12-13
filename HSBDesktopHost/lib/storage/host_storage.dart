import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import '../models/desktop_models.dart';

class HostStorage {
  final Directory? overrideDir;
  late final Directory dataDir;
  late final File _configFile;

  String hostId = '';
  DesktopPermissionsConfig permissions = const DesktopPermissionsConfig();
  DesktopLlmConfig llmConfig = const DesktopLlmConfig();
  List<TrustedMobileDevice> trustedDevices = [];

  HostStorage({this.overrideDir});

  Future<void> init() async {
    dataDir = overrideDir ?? _resolveStorageDirectory();
    if (!await dataDir.exists()) {
      await dataDir.create(recursive: true);
    }
    _configFile = File('${dataDir.path}${Platform.pathSeparator}host_config.json');
    await _load();
  }

  Directory _resolveStorageDirectory() {
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.';
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? '$home${Platform.pathSeparator}AppData${Platform.pathSeparator}Roaming';
      return Directory('$appData${Platform.pathSeparator}com.never88gone.thlbrowserios');
    } else if (Platform.isMacOS) {
      return Directory('$home/Library/Application Support/com.never88gone.thlbrowserios');
    } else {
      return Directory('$home/.hsb_desktop_host');
    }
  }

  Future<void> _load() async {
    if (await _configFile.exists()) {
      try {
        final raw = await _configFile.readAsString();
        final map = jsonDecode(raw) as Map<String, dynamic>;
        hostId = (map['hostId'] as String? ?? '').trim();
        if (map['permissions'] is Map<String, dynamic>) {
          permissions = DesktopPermissionsConfig.fromJson(map['permissions'] as Map<String, dynamic>);
        }
        if (map['llmConfig'] is Map<String, dynamic>) {
          llmConfig = DesktopLlmConfig.fromJson(map['llmConfig'] as Map<String, dynamic>);
        }
        if (map['trustedDevices'] is List) {
          trustedDevices = (map['trustedDevices'] as List)
              .whereType<Map<String, dynamic>>()
              .map(TrustedMobileDevice.fromJson)
              .toList();
        }
      } catch (_) {}
    }

    if (hostId.isEmpty) {
      hostId = _generateUuidV4();
      await save();
    }
  }

  Future<void> save() async {
    final map = {
      'hostId': hostId,
      'permissions': permissions.toJson(),
      'llmConfig': llmConfig.toJson(),
      'trustedDevices': trustedDevices.map((e) => e.toJson()).toList(),
    };
    await _configFile.writeAsString(const JsonEncoder.withIndent('  ').convert(map), flush: true);
  }

  static String hashToken(String rawToken) {
    return sha256.convert(utf8.encode(rawToken)).toString();
  }

  static String generateSecureToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String generateSixDigitPin() {
    final rng = Random.secure();
    return List.generate(6, (_) => rng.nextInt(10).toString()).join();
  }

  static String _generateUuidV4() {
    final rng = Random.secure();
    final b = List<int>.generate(16, (_) => rng.nextInt(256));
    b[6] = (b[6] & 0x0F) | 0x40;
    b[8] = (b[8] & 0x3F) | 0x80;
    String hex(int i) => b[i].toRadixString(16).padLeft(2, '0');
    return '${hex(0)}${hex(1)}${hex(2)}${hex(3)}-${hex(4)}${hex(5)}-${hex(6)}${hex(7)}-${hex(8)}${hex(9)}-${hex(10)}${hex(11)}${hex(12)}${hex(13)}${hex(14)}${hex(15)}';
  }
}
