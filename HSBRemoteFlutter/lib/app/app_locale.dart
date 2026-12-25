import 'package:flutter/widgets.dart';

import '../data/services/storage_service.dart';
import '../l10n/app_localizations.dart';

/// 便捷访问生成的强类型本地化文本：`context.l10n.homeSettings`
extension AppLocalizationsContextX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// 应用语言偏好模式（null = 跟随系统；其余直接对应 ARB 文件的 languageCode）
class AppLocaleController extends ChangeNotifier {
  AppLocaleController({StorageService? storage, Locale? initialLocale})
    : _storage = storage ?? StorageService() {
    if (initialLocale != null) {
      _locale = initialLocale;
    } else {
      _loadSaved();
    }
  }

  final StorageService _storage;
  Locale? _locale;

  /// 当前手动指定的语言；为 null 时跟随系统语言
  Locale? get locale => _locale;

  /// 持久化存储用的键值（'system' 或 ISO 语言代码如 'en' / 'zh' / 'ja'）
  String get languageKey => _locale?.languageCode ?? 'system';

  /// 支持扩展任意 ARB 语言：只需新增 `lib/l10n/app_<code>.arb` 即可自动出现在列表中
  List<Locale> get supportedLocales => AppLocalizations.supportedLocales;

  /// 某语言在语言选择器中的自称名称（无需在代码中维护多语言映射）
  static String nativeNameFor(Locale locale) => switch (locale.languageCode) {
    'zh' => '简体中文',
    'en' => 'English',
    'ja' => '日本語',
    'ko' => '한국어',
    'fr' => 'Français',
    'de' => 'Deutsch',
    'es' => 'Español',
    'ru' => 'Русский',
    _ => locale.languageCode.toUpperCase(),
  };

  Future<void> _loadSaved() async {
    final saved = await _storage.getAppLanguageMode();
    final next = _parse(saved);
    if (next != _locale) {
      _locale = next;
      notifyListeners();
    }
  }

  Locale? _parse(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'system') return null;
    for (final loc in AppLocalizations.supportedLocales) {
      if (loc.languageCode == raw) return loc;
    }
    return null;
  }

  Future<void> setLocale(Locale? next) async {
    if (_locale == next) return;
    _locale = next;
    notifyListeners();
    await _storage.setAppLanguageMode(next?.languageCode ?? 'system');
  }
}
