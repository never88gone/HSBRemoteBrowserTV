import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_locale.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生 `ModernAboutView.swift` 关于我们页面
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  static const String appVersion = '1.0.6 (1)';

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  bool _copiedToastVisible = false;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _copyVersion() {
    final name = context.l10n.appTitle;
    Clipboard.setData(ClipboardData(text: '$name ${AboutPage.appVersion}'));
    _toastTimer?.cancel();
    setState(() => _copiedToastVisible = true);
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedToastVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  IosSubpageHeader(title: l10n.settingsAbout),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >= DuoMetrics.wideBreakpoint;
                        if (isWide) {
                          final colW = DuoMetrics.columnWidth(
                            constraints.maxWidth,
                          );
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              DuoMetrics.outerPadding,
                              12,
                              DuoMetrics.trailingPadding,
                              28,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: colW,
                                  child: _brandHeroCard(context),
                                ),
                                const SizedBox(width: DuoMetrics.columnGap),
                                SizedBox(
                                  width: colW,
                                  child: Column(
                                    children: [
                                      _highlightsCard(context),
                                      const SizedBox(height: 14),
                                      _localFirstCard(context),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                          child: Column(
                            children: [
                              _brandHeroCard(context),
                              const SizedBox(height: 18),
                              _highlightsCard(context),
                              const SizedBox(height: 16),
                              _localFirstCard(context),
                              const SizedBox(height: 18),
                              Text(
                                l10n.aboutCopyright,
                                style: const TextStyle(
                                  color: DuoPalette.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 24,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _copiedToastVisible ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: DuoPalette.strokeBright,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              color: DuoPalette.readyGreen,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.aboutVersionCopied,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _brandHeroCard(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
      decoration: BoxDecoration(
        color: DuoPalette.cardFill,
        borderRadius: BorderRadius.circular(DuoMetrics.cardRadius),
        border: Border.all(color: DuoPalette.stroke, width: 0.9),
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 118,
                height: 118,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: DuoPalette.hawthornRed.withValues(alpha: 0.30),
                      blurRadius: 34,
                      spreadRadius: 4,
                    ),
                  ],
                ),
              ),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: DuoPalette.hawthornRed.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: DuoPalette.hawthornRed.withValues(alpha: 0.32),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22.5),
                  child: ColoredBox(
                    color: const Color(0xFF222222),
                    child: Image.asset(
                      'assets/images/brandlogo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: DuoPalette.cardElevated,
                        child: const Icon(
                          CupertinoIcons.tv_fill,
                          color: Colors.white,
                          size: 44,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l10n.appTitle,
            style: const TextStyle(
              color: DuoPalette.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.aboutTagline,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: DuoPalette.textSecondary,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: _copyVersion,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: DuoPalette.cardElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: DuoPalette.stroke, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.aboutVersionBadge(AboutPage.appVersion),
                    style: const TextStyle(
                      color: DuoPalette.textSecondary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    CupertinoIcons.doc_on_doc,
                    color: DuoPalette.textMuted,
                    size: 13,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.aboutCopyright,
            style: const TextStyle(color: DuoPalette.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _highlightsCard(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: DuoPalette.cardFill,
        borderRadius: BorderRadius.circular(DuoMetrics.cardRadius),
        border: Border.all(color: DuoPalette.stroke, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.aboutHighlightsHeader,
            style: const TextStyle(
              color: DuoPalette.hawthornRed,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _featureRow(
            icon: CupertinoIcons.device_phone_portrait,
            tint: DuoPalette.hawthornRed,
            title: l10n.aboutFeature1Title,
            detail: l10n.aboutFeature1Detail,
          ),
          const SizedBox(height: 14),
          _featureRow(
            icon: CupertinoIcons.sparkles,
            tint: DuoPalette.brandBlue,
            title: l10n.aboutFeature2Title,
            detail: l10n.aboutFeature2Detail,
          ),
          const SizedBox(height: 14),
          _featureRow(
            icon: CupertinoIcons.rectangle_split_3x1,
            tint: DuoPalette.readyGreen,
            title: l10n.aboutFeature3Title,
            detail: l10n.aboutFeature3Detail,
          ),
        ],
      ),
    );
  }

  Widget _featureRow({
    required IconData icon,
    required Color tint,
    required String title,
    required String detail,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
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
                color: DuoPalette.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: const TextStyle(
                color: DuoPalette.textSecondary,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _localFirstCard(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DuoPalette.cardFill,
        borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
        border: Border.all(color: DuoPalette.stroke, width: 0.9),
      ),
      child: Row(
        children: [
          const Icon(
            CupertinoIcons.checkmark_seal_fill,
            color: DuoPalette.readyGreen,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.aboutLocalFirstTitle,
                  style: const TextStyle(
                    color: DuoPalette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.aboutLocalFirstDetail,
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
