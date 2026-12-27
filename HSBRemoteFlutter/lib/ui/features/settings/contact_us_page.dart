import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_locale.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/duo_theme.dart';

enum _ContactType { url, email }

class _ContactChannel {
  const _ContactChannel({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    required this.tint,
    required this.type,
  });

  final String title;
  final String subtitle;
  final String value;
  final IconData icon;
  final Color tint;
  final _ContactType type;
}

/// 1:1 复刻原生 `ModernContactUsView.swift` 联系我们页面
/// （官方网站、Telegram 交流群、客服邮箱、GitHub 开源仓库 + 一键复制与底部胶囊 Toast）
class ContactUsPage extends StatefulWidget {
  const ContactUsPage({super.key});

  @override
  State<ContactUsPage> createState() => _ContactUsPageState();
}

class _ContactUsPageState extends State<ContactUsPage> {
  String? _copiedBannerText;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  List<_ContactChannel> _buildChannels(BuildContext context) {
    final l10n = context.l10n;
    return [
      _ContactChannel(
        title: l10n.contactOfficialWebsite,
        subtitle: 'https://www.thltv.com/',
        value: 'https://www.thltv.com/',
        icon: CupertinoIcons.globe,
        tint: DuoPalette.brandBlue,
        type: _ContactType.url,
      ),
      _ContactChannel(
        title: l10n.contactTelegramGroup,
        subtitle: 'https://t.me/tanghulutvos',
        value: 'https://t.me/tanghulutvos',
        icon: CupertinoIcons.paperplane_fill,
        tint: DuoPalette.readyGreen,
        type: _ContactType.url,
      ),
      _ContactChannel(
        title: l10n.contactSupportEmail,
        subtitle: 'support@thltv.com',
        value: 'support@thltv.com',
        icon: CupertinoIcons.mail_solid,
        tint: DuoPalette.warmOrange,
        type: _ContactType.email,
      ),
      _ContactChannel(
        title: l10n.contactGitHubRepo,
        subtitle: 'github.com/never88gone/HSBRemoteBrowserTV',
        value: 'https://github.com/never88gone/HSBRemoteBrowserTV',
        icon: CupertinoIcons.chevron_left_slash_chevron_right,
        tint: DuoPalette.brandPurple,
        type: _ContactType.url,
      ),
    ];
  }

  Future<void> _handleTap(_ContactChannel item) async {
    final uri = Uri.parse(
      item.type == _ContactType.email ? 'mailto:${item.value}' : item.value,
    );
    var launched = false;
    try {
      launched = await launchUrl(
        uri,
        mode: item.type == _ContactType.email
            ? LaunchMode.externalApplication
            : LaunchMode.platformDefault,
      );
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      await _showFallbackAlert(item);
    }
  }

  Future<void> _showFallbackAlert(_ContactChannel item) async {
    final l10n = context.l10n;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1C1D24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          item.title,
          style: const TextStyle(color: DuoPalette.textPrimary),
        ),
        content: Text(
          '${l10n.contactAlertAddressLabel}: ${item.value}',
          style: const TextStyle(color: DuoPalette.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonClose),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _copyToClipboard(item.value);
            },
            child: Text(
              l10n.contactCopyAddress,
              style: const TextStyle(color: DuoPalette.brandBlue),
            ),
          ),
        ],
      ),
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _toastTimer?.cancel();
    setState(() {
      _copiedBannerText = context.l10n.contactCopiedToast(text);
    });
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedBannerText = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final channels = _buildChannels(context);

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  IosSubpageHeader(title: l10n.settingsContact),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >= DuoMetrics.wideBreakpoint;
                        final hPad = isWide ? DuoMetrics.outerPadding : 16.0;
                        return SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            hPad,
                            8,
                            isWide ? DuoMetrics.trailingPadding : 16.0,
                            36,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _introBanner(l10n),
                              const SizedBox(height: 18),
                              if (isWide)
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: channels.length,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: DuoMetrics.columnGap,
                                    mainAxisExtent: 74,
                                  ),
                                  itemBuilder: (_, i) =>
                                      _channelCard(channels[i]),
                                )
                              else
                                Column(
                                  children: [
                                    for (var i = 0; i < channels.length; i++) ...[
                                      if (i > 0) const SizedBox(height: 12),
                                      _channelCard(channels[i]),
                                    ],
                                  ],
                                ),
                              const SizedBox(height: 18),
                              Text(
                                l10n.contactFooterHint,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: DuoPalette.textMuted,
                                  fontSize: 12.5,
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
              // 底部复制成功黑色胶囊 Toast
              Positioned(
                left: 18,
                right: 18,
                bottom: 24,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _copiedBannerText != null ? 1.0 : 0.0,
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
                            Flexible(
                              child: Text(
                                _copiedBannerText ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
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

  Widget _introBanner(AppLocalizations l10n) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: DuoPalette.cardFill,
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      border: Border.all(color: DuoPalette.stroke, width: 0.9),
    ),
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: DuoPalette.hawthornRed.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            CupertinoIcons.bubble_left_bubble_right_fill,
            color: DuoPalette.hawthornRed,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.contactIntroTitle,
                style: const TextStyle(
                  color: DuoPalette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.contactIntroSub,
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

  Widget _channelCard(_ContactChannel item) => Material(
    color: DuoPalette.cardFill,
    borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
    child: InkWell(
      borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
      onTap: () => _handleTap(item),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DuoMetrics.innerCardRadius),
          border: Border.all(color: DuoPalette.stroke, width: 0.9),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: item.tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.icon, color: item.tint, size: 19),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: DuoPalette.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: DuoPalette.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _copyToClipboard(item.value),
              tooltip: context.l10n.contactCopyAddress,
              icon: const Icon(
                CupertinoIcons.doc_on_doc,
                color: DuoPalette.textMuted,
                size: 17,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
