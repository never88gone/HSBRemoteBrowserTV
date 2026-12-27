import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/services/storage_service.dart';
import '../../core/duo_theme.dart';
import 'about_page.dart';

/// 1:1 复刻原生 `ModernSettingsView.swift` 系统设置页
/// （3 大核心分区 + 应用语言切换 + 宽屏双栏 Bento 自适应 + 4 个独立子页面）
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

  String _localizedLangName(BuildContext context, String key) {
    final l10n = context.l10n;
    return switch (key) {
      'Auto' => l10n.settingsAutoDetect,
      'Chinese' => l10n.langNameChinese,
      'English' => l10n.langNameEnglish,
      'Japanese' => l10n.langNameJapanese,
      'Korean' => l10n.langNameKorean,
      'French' => l10n.langNameFrench,
      'German' => l10n.langNameGerman,
      'Spanish' => l10n.langNameSpanish,
      'Russian' => l10n.langNameRussian,
      _ => key,
    };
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
                  _localizedLangName(ctx, lang),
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
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide =
                        constraints.maxWidth >= DuoMetrics.wideBreakpoint;
                    if (isWide) {
                      final colW = DuoMetrics.columnWidth(constraints.maxWidth);
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          DuoMetrics.outerPadding,
                          8,
                          DuoMetrics.trailingPadding,
                          24,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: colW,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _aiSection(context),
                                  const SizedBox(height: 18),
                                  _translationSection(context, localeCtrl),
                                ],
                              ),
                            ),
                            const SizedBox(width: DuoMetrics.columnGap),
                            SizedBox(
                              width: colW,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _systemInfoSection(context),
                                  const SizedBox(height: 18),
                                  _versionFooterCard(context),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
                      children: [
                        _aiSection(context),
                        const SizedBox(height: 20),
                        _translationSection(context, localeCtrl),
                        const SizedBox(height: 20),
                        _systemInfoSection(context),
                        const SizedBox(height: 20),
                        Center(
                          child: Text(
                            '${l10n.settingsVersionLabel} ${AboutPage.appVersion}',
                            style: const TextStyle(
                              color: DuoPalette.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aiSection(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.llmTest),
          ),
        ]),
      ],
    );
  }

  Widget _translationSection(
    BuildContext context,
    AppLocaleController localeCtrl,
  ) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.settingsSectionLang),
        _groupCard([
          _row(
            icon: CupertinoIcons.textformat,
            tint: DuoPalette.hawthornRed,
            title: l10n.settingsAppLanguage,
            trailing: _currentLocaleLabel(context, localeCtrl.locale),
            onTap: () => _pickAppLanguage(localeCtrl),
          ),
          _row(
            icon: CupertinoIcons.chat_bubble_text_fill,
            tint: DuoPalette.brandBlue,
            title: l10n.settingsSrcLang,
            trailing: _localizedLangName(context, _srcLang),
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
            trailing: _localizedLangName(context, _dstLang),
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
      ],
    );
  }

  Widget _systemInfoSection(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.settingsSectionAbout),
        _groupCard([
          _row(
            icon: CupertinoIcons.layers_alt_fill,
            tint: DuoPalette.brandBlue,
            title: l10n.settingsOpenSource,
            subtitle: l10n.settingsOpenSourceSub,
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.openSourceLibraries),
          ),
          _row(
            icon: CupertinoIcons.hand_raised_fill,
            tint: DuoPalette.readyGreen,
            title: l10n.settingsPrivacy,
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.privacyPolicy),
          ),
          _row(
            icon: CupertinoIcons.mail_solid,
            tint: DuoPalette.warmOrange,
            title: l10n.settingsContact,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.contactUs),
          ),
          _row(
            icon: CupertinoIcons.info_circle_fill,
            tint: DuoPalette.hawthornRed,
            title: l10n.settingsAbout,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.about),
          ),
        ]),
      ],
    );
  }

  Widget _versionFooterCard(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DuoPalette.cardFill,
        borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
        border: Border.all(color: DuoPalette.stroke, width: 0.9),
      ),
      child: Row(
        children: [
          const Icon(
            CupertinoIcons.device_phone_portrait,
            color: DuoPalette.hawthornRed,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.settingsVersionLabel} ${AboutPage.appVersion}',
                  style: const TextStyle(
                    color: DuoPalette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.settingsFooterArchitecture,
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupCard(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      color: DuoPalette.cardFill,
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      border: Border.all(color: DuoPalette.stroke, width: 0.9),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 0.6,
              indent: 56,
              color: DuoPalette.stroke,
            ),
          rows[i],
        ],
      ],
    ),
  );

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(left: 6, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        color: DuoPalette.textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w700,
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
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: tint, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: DuoPalette.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: DuoPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Text(
                trailing,
                style: const TextStyle(
                  color: DuoPalette.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(
              CupertinoIcons.chevron_right,
              color: DuoPalette.textMuted,
              size: 13,
            ),
          ],
        ),
      ),
    );
  }
}
