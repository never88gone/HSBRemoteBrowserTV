import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// 统一持久化存储服务（普通偏好使用 SharedPreferences，密钥/凭据使用 SecureStorage）
class StorageService {
  StorageService({
    this._prefs,
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  SharedPreferences? _prefs;
  final FlutterSecureStorage _secureStorage;

  static const _clientUuidKey = 'hsb_client_uuid_v1';
  static const _translationSrcKey = 'HSBTranslationSourceLanguage';
  static const _translationDstKey = 'HSBTranslationTargetLanguage';
  static const _syncedLlmConfigKey = 'hsb_synced_llm_config_v1';
  static const _customLlmConfigKey = 'hsb_custom_llm_config_v1';
  static const _pairedBrowserKey = 'hsb_paired_browser_record_v1';
  static const _pairedDesktopPrefix = 'hsb_paired_desktop_';
  static const _pairedAndroidPrefix = 'hsb_paired_android_';
  static const _pairedAppleMacPrefix = 'hsb_apple_mac_';
  static const _pairedAppleCredsPrefix = 'hsb_apple_creds_v1_';
  static const _dailyActionCountKey = 'hsb_daily_action_count';
  static const _dailyActionDateKey = 'hsb_daily_action_date';
  static const _appLanguageModeKey = 'hsb_app_language_mode_v1';

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<String> getOrCreateClientUuid() async {
    final prefs = await _ensurePrefs();
    final existing = prefs.getString(_clientUuidKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final generated = const Uuid().v4();
    await prefs.setString(_clientUuidKey, generated);
    return generated;
  }

  Future<String> getTranslationSourceLanguage() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_translationSrcKey) ?? 'Auto';
  }

  Future<void> setTranslationSourceLanguage(String lang) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_translationSrcKey, lang);
  }

  Future<String> getTranslationTargetLanguage() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_translationDstKey) ?? 'Chinese';
  }

  Future<void> setTranslationTargetLanguage(String lang) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_translationDstKey, lang);
  }

  Future<int> getDailyActionCount() async {
    final prefs = await _ensurePrefs();
    final today = _todayKey();
    if (prefs.getString(_dailyActionDateKey) != today) {
      return 0;
    }
    return prefs.getInt(_dailyActionCountKey) ?? 0;
  }

  Future<int> incrementDailyActionCount() async {
    final prefs = await _ensurePrefs();
    final today = _todayKey();
    final current = prefs.getString(_dailyActionDateKey) == today
        ? (prefs.getInt(_dailyActionCountKey) ?? 0)
        : 0;
    final next = current + 1;
    await prefs.setString(_dailyActionDateKey, today);
    await prefs.setInt(_dailyActionCountKey, next);
    return next;
  }

  Future<void> saveBrowserPairingRecord(Map<String, dynamic> record) async {
    await _secureStorage.write(
      key: _pairedBrowserKey,
      value: jsonEncode(record),
    );
  }

  Future<Map<String, dynamic>?> loadBrowserPairingRecord() async {
    final raw = await _secureStorage.read(key: _pairedBrowserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearBrowserPairingRecord() async {
    await _secureStorage.delete(key: _pairedBrowserKey);
  }

  Future<void> saveDesktopCredential(
    String hostKey,
    Map<String, dynamic> record,
  ) async {
    await _secureStorage.write(
      key: '$_pairedDesktopPrefix$hostKey',
      value: jsonEncode(record),
    );
  }

  Future<Map<String, dynamic>?> loadDesktopCredential(String hostKey) async {
    final raw = await _secureStorage.read(key: '$_pairedDesktopPrefix$hostKey');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> removeDesktopCredential(String hostKey) async {
    await _secureStorage.delete(key: '$_pairedDesktopPrefix$hostKey');
  }

  Future<void> saveAndroidPairedRecord(
    String deviceKey,
    Map<String, dynamic> record,
  ) async {
    await _secureStorage.write(
      key: '$_pairedAndroidPrefix$deviceKey',
      value: jsonEncode(record),
    );
  }

  Future<Map<String, dynamic>?> loadAndroidPairedRecord(
    String deviceKey,
  ) async {
    final raw = await _secureStorage.read(
      key: '$_pairedAndroidPrefix$deviceKey',
    );
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> removeAndroidPairedRecord(String deviceKey) async {
    await _secureStorage.delete(key: '$_pairedAndroidPrefix$deviceKey');
  }

  Future<void> saveMacAddress(String deviceId, String mac) async {
    final prefs = await _ensurePrefs();
    await prefs.setString('$_pairedAppleMacPrefix$deviceId', mac);
  }

  Future<String?> loadMacAddress(String deviceId) async {
    final prefs = await _ensurePrefs();
    return prefs.getString('$_pairedAppleMacPrefix$deviceId');
  }

  Future<void> saveAppleTVCredentials(
    String deviceKey,
    Map<String, dynamic> json,
  ) async {
    await _secureStorage.write(
      key: '$_pairedAppleCredsPrefix$deviceKey',
      value: jsonEncode(json),
    );
  }

  Future<Map<String, dynamic>?> loadAppleTVCredentials(String deviceKey) async {
    final raw = await _secureStorage.read(
      key: '$_pairedAppleCredsPrefix$deviceKey',
    );
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> removeAppleTVCredentials(String deviceKey) async {
    await _secureStorage.delete(key: '$_pairedAppleCredsPrefix$deviceKey');
  }

  Future<void> saveSyncedLlmConfig(Map<String, dynamic> json) async {
    await _secureStorage.write(key: _syncedLlmConfigKey, value: jsonEncode(json));
  }

  Future<Map<String, dynamic>?> loadSyncedLlmConfig() async {
    final raw = await _secureStorage.read(key: _syncedLlmConfigKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCustomLlmConfig(Map<String, dynamic> json) async {
    await _secureStorage.write(key: _customLlmConfigKey, value: jsonEncode(json));
  }

  Future<Map<String, dynamic>?> loadCustomLlmConfig() async {
    final raw = await _secureStorage.read(key: _customLlmConfigKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<String> getAppLanguageMode() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_appLanguageModeKey) ?? 'system';
  }

  Future<void> setAppLanguageMode(String mode) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_appLanguageModeKey, mode);
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}
