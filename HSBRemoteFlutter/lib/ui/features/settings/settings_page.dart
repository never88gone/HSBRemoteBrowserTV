import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/services/storage_service.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生 iOS Grouped 深色设置页（基于 ARB 扩展多语言）
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final StorageService _storage = StorageService();
  String _srcLang = 'Auto';
  String _dstLang = 'Chinese';

  static const _srcOptions = [
    'Auto',
    'Chinese',
    'English',
    'Japanese',
    'Korean',
    'French',
    'German',
    'Spanish',
    'Russian',
  ];
  static const _dstOptions = [
    'Chinese',
    'English',
    'Japanese',
    'Korean',
    'French',
    'German',
    'Spanish',
    'Russian',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _storage.getTranslationSourceLanguage();
    final d = await _storage.getTranslationTargetLanguage();
    if (!mounted) return;
    setState(() {
      _srcLang = s;
      _dstLang = d;
    });
  }

  String _currentLocaleLabel(BuildContext context, Locale? loc) {
    if (loc == null) return context.l10n.settingsFollowSystem;
    return AppLocaleController.nativeNameFor(loc);
  }

  Future<void> _pickAppLanguage(AppLocaleController localeCtrl) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1A1B23),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final l10n = ctx.l10n;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                child: Text(
                  l10n.settingsAppLanguage,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ListTile(
                title: Text(
                  l10n.settingsFollowSystem,
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: localeCtrl.locale == null
                    ? const Icon(
                        CupertinoIcons.checkmark_alt,
                        color: DuoPalette.readyGreen,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, 'system'),
              ),
              for (final loc in localeCtrl.supportedLocales)
                ListTile(
                  title: Text(
                    AppLocaleController.nativeNameFor(loc),
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: localeCtrl.locale?.languageCode == loc.languageCode
                      ? const Icon(
                          CupertinoIcons.checkmark_alt,
                          color: DuoPalette.readyGreen,
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, loc.languageCode),
                ),
            ],
          ),
        );
      },
    );
    if (picked == null) return;
    if (picked == 'system') {
      await localeCtrl.setLocale(null);
    } else {
      await localeCtrl.setLocale(Locale(picked));
    }
  }

  Future<void> _pickLanguage({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1A1B23),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ...options.map(
              (lang) => ListTile(
                title: Text(
                  lang == 'Auto' ? ctx.l10n.settingsAutoDetect : lang,
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: lang == current
                    ? const Icon(
                        CupertinoIcons.checkmark_alt,
                        color: DuoPalette.readyGreen,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, lang),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localeCtrl = context.watch<AppLocaleController>();

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(title: l10n.settingsTitle),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    _sectionTitle(l10n.settingsSectionAi),
                    _groupCard([
                      _row(
                        icon: CupertinoIcons.cube_box_fill,
                        tint: DuoPalette.brandPurple,
                        title: l10n.settingsModelCenter,
                        subtitle: l10n.settingsModelCenterSub,
                        onTap: () => Navigator.of(context)
                            .pushNamed(AppRoutes.aiModelCenter),
                      ),
                      _row(
                        icon: CupertinoIcons.sparkles,
                        tint: DuoPalette.readyGreen,
                        title: l10n.settingsAiLab,
                        subtitle: l10n.settingsAiLabSub,
                        onTap: () => Navigator.of(context)
                            .pushNamed(AppRoutes.llmTest),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    _sectionTitle(l10n.settingsSectionLang),
                    _groupCard([
                      _row(
                        icon: CupertinoIcons.textformat,
                        tint: DuoPalette.accentRed,
                        title: l10n.settingsAppLanguage,
                        trailing: _currentLocaleLabel(context, localeCtrl.locale),
                        onTap: () => _pickAppLanguage(localeCtrl),
                      ),
                      _row(
                        icon: CupertinoIcons.globe,
                        tint: DuoPalette.brandBlue,
                        title: l10n.settingsSrcLang,
                        trailing: _srcLang == 'Auto'
                            ? l10n.settingsAutoDetect
                            : _srcLang,
                        onTap: () => _pickLanguage(
                          title: l10n.settingsPickSrcTitle,
                          options: _srcOptions,
                          current: _srcLang,
                          onSelected: (v) async {
                            await _storage.setTranslationSourceLanguage(v);
                            setState(() => _srcLang = v);
                          },
                        ),
                      ),
                      _row(
                        icon: CupertinoIcons.book_fill,
                        tint: DuoPalette.warmOrange,
                        title: l10n.settingsDstLang,
                        trailing: _dstLang,
                        onTap: () => _pickLanguage(
                          title: l10n.settingsPickDstTitle,
                          options: _dstOptions,
                          current: _dstLang,
                          onSelected: (v) async {
                            await _storage.setTranslationTargetLanguage(v);
                            setState(() => _dstLang = v);
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    _sectionTitle(l10n.settingsSectionAbout),
                    _groupCard([
                      _row(
                        icon: CupertinoIcons.layers_alt_fill,
                        tint: DuoPalette.brandBlue,
                        title: l10n.settingsOpenSource,
                        onTap: () => _showInfoPage(
                          title: l10n.settingsOpenSource,
                          body: '• Flutter / Dart SDK\n'
                              '• BouncyCastle (bctls-jdk18on / bcprov-jdk18on)\n'
                              '• provider / http / crypto / cryptography\n'
                              '• mobile_scanner / shared_preferences / flutter_secure_storage',
                        ),
                      ),
                      _row(
                        icon: CupertinoIcons.shield_fill,
                        tint: DuoPalette.readyGreen,
                        title: l10n.settingsPrivacy,
                        onTap: () => _showInfoPage(
                          title: l10n.settingsPrivacy,
                          body: l10n.settingsPrivacyBody,
                        ),
                      ),
                      _row(
                        icon: CupertinoIcons.mail_solid,
                        tint: DuoPalette.warmOrange,
                        title: l10n.settingsContact,
                        onTap: () => _showInfoPage(
                          title: l10n.settingsContact,
                          body: l10n.settingsContactBody,
                        ),
                      ),
                      _row(
                        icon: CupertinoIcons.info_circle_fill,
                        tint: DuoPalette.accentRed,
                        title: l10n.settingsAbout,
                        onTap: () => _showInfoPage(
                          title: l10n.settingsAboutTitle,
                          body: l10n.settingsAboutBody,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    Center(
                      child: Text(
                        l10n.settingsFooterVersion,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.36),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _groupCard(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF191B22),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.07),
        width: 0.8,
      ),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 0.6,
              indent: 56,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          rows[i],
        ],
      ],
    ),
  );

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(left: 8, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.50),
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _row({
    required IconData icon,
    required Color tint,
    required String title,
    String? subtitle,
    String? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: tint, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.46),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.54),
                  fontSize: 13.5,
                ),
              ),
            const SizedBox(width: 4),
            Icon(
              CupertinoIcons.chevron_right,
              color: Colors.white.withValues(alpha: 0.32),
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoPage({required String title, required String body}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: AuroraBackground(
            child: SafeArea(
              child: Column(
                children: [
                  IosSubpageHeader(title: title),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: const Color(0xFF191B22),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          body,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 14.5,
                            height: 1.7,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
