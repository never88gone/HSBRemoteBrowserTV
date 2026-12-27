import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app/app_locale.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/duo_theme.dart';

class _PrivacyClause {
  const _PrivacyClause({
    required this.title,
    required this.content,
    required this.icon,
    required this.tint,
  });

  final String title;
  final String content;
  final IconData icon;
  final Color tint;
}

/// 1:1 复刻原生 `ModernPrivacyPolicyView.swift` 隐私政策详情页面
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final clauses = [
      _PrivacyClause(
        title: l10n.privacyClause1Title,
        content: l10n.privacyClause1Body,
        icon: CupertinoIcons.lock_shield_fill,
        tint: DuoPalette.readyGreen,
      ),
      _PrivacyClause(
        title: l10n.privacyClause2Title,
        content: l10n.privacyClause2Body,
        icon: CupertinoIcons.wifi,
        tint: DuoPalette.brandBlue,
      ),
      _PrivacyClause(
        title: l10n.privacyClause3Title,
        content: l10n.privacyClause3Body,
        icon: CupertinoIcons.device_phone_portrait,
        tint: DuoPalette.brandPurple,
      ),
      _PrivacyClause(
        title: l10n.privacyClause4Title,
        content: l10n.privacyClause4Body,
        icon: CupertinoIcons.envelope_badge_fill,
        tint: DuoPalette.warmOrange,
      ),
    ];

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(title: l10n.settingsPrivacy),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide =
                        constraints.maxWidth >= DuoMetrics.wideBreakpoint;
                    return SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isWide ? DuoMetrics.outerPadding : 16,
                        8,
                        isWide ? DuoMetrics.trailingPadding : 16,
                        28,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _bannerCard(l10n),
                          const SizedBox(height: 16),
                          if (isWide)
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: clauses.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: DuoMetrics.columnGap,
                                mainAxisExtent: 196,
                              ),
                              itemBuilder: (_, i) => _clauseCard(clauses[i]),
                            )
                          else
                            Column(
                              children: [
                                for (var i = 0; i < clauses.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 14),
                                  _clauseCard(clauses[i]),
                                ],
                              ],
                            ),
                        ],
                      ),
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

  Widget _bannerCard(AppLocalizations l10n) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: DuoPalette.cardFill,
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      border: Border.all(color: DuoPalette.stroke, width: 0.9),
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DuoPalette.readyGreen.withValues(alpha: 0.16),
          ),
          child: const Icon(
            CupertinoIcons.hand_raised_fill,
            color: DuoPalette.readyGreen,
            size: 21,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.privacyBannerTitle,
                style: const TextStyle(
                  color: DuoPalette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                l10n.privacyBannerSub,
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

  Widget _clauseCard(_PrivacyClause clause) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: DuoPalette.cardFill,
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      border: Border.all(color: DuoPalette.stroke, width: 0.9),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: clause.tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(clause.icon, color: clause.tint, size: 16),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                clause.title,
                style: const TextStyle(
                  color: DuoPalette.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          clause.content,
          style: const TextStyle(
            color: DuoPalette.textSecondary,
            fontSize: 13.5,
            height: 1.55,
          ),
        ),
      ],
    ),
  );
}
