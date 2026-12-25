import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/app_locale.dart';
import '../../../core/duo_theme.dart';

enum ConnectionGuideType { browser, system }

/// 1:1 复刻原生 `ConnectionGuideModalView.swift` 居中圆角引导卡片弹窗
Future<void> showConnectionGuideSheet(
  BuildContext context, {
  required ConnectionGuideType type,
  required VoidCallback onPrimaryAction,
}) {
  final isBrowser = type == ConnectionGuideType.browser;
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (ctx) {
      final l10n = ctx.l10n;
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 344),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          decoration: BoxDecoration(
            color: const Color(0xFF191B23),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx),
                  child: Icon(
                    CupertinoIcons.xmark_circle_fill,
                    size: 24,
                    color: Colors.white.withValues(alpha: 0.38),
                  ),
                ),
              ),
              Icon(
                isBrowser ? CupertinoIcons.tv : CupertinoIcons.tv_fill,
                size: 40,
                color: DuoPalette.brandBlue,
              ),
              const SizedBox(height: 10),
              Text(
                isBrowser ? l10n.guideBrowserTitle : l10n.guideSystemTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isBrowser ? l10n.guideBrowserSub : l10n.guideSystemSub,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.56),
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              if (isBrowser) ...[
                _GuideStepRow(
                  step: 1,
                  title: l10n.guideBrowserStep1Title,
                  detail: l10n.guideBrowserStep1Detail,
                ),
                const SizedBox(height: 12),
                _GuideStepRow(
                  step: 2,
                  title: l10n.guideBrowserStep2Title,
                  detail: l10n.guideBrowserStep2Detail,
                ),
                const SizedBox(height: 12),
                _GuideStepRow(
                  step: 3,
                  title: l10n.guideBrowserStep3Title,
                  detail: l10n.guideBrowserStep3Detail,
                ),
              ] else ...[
                _GuideStepRow(
                  step: 1,
                  title: l10n.guideSystemStep1Title,
                  detail: l10n.guideSystemStep1Detail,
                ),
                const SizedBox(height: 12),
                _GuideStepRow(
                  step: 2,
                  title: l10n.guideSystemStep2Title,
                  detail: l10n.guideSystemStep2Detail,
                ),
                const SizedBox(height: 12),
                _GuideStepRow(
                  step: 3,
                  title: l10n.guideSystemStep3Title,
                  detail: l10n.guideSystemStep3Detail,
                ),
              ],
              const SizedBox(height: 20),
              TactilePressable(
                onTap: () {
                  Navigator.pop(ctx);
                  onPrimaryAction();
                },
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    color: DuoPalette.brandBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isBrowser
                            ? Icons.qr_code_scanner_rounded
                            : CupertinoIcons.link,
                        size: 18,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isBrowser
                            ? l10n.guideBrowserPrimary
                            : l10n.guideSystemPrimary,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    isBrowser ? l10n.commonNotNow : l10n.commonGotIt,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.56),
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _GuideStepRow extends StatelessWidget {
  const _GuideStepRow({
    required this.step,
    required this.title,
    required this.detail,
  });

  final int step;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DuoPalette.brandBlue.withValues(alpha: 0.16),
          ),
          child: Center(
            child: Text(
              '$step',
              style: const TextStyle(
                color: DuoPalette.brandBlue,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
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
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.54),
                  fontSize: 12,
                  height: 1.38,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
