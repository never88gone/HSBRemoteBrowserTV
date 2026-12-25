import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/app_locale.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../core/duo_theme.dart';

class TanghuluAppItem {
  const TanghuluAppItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.bundleId,
    this.url,
    required this.icon,
    required this.accentColor,
    this.targetMode = 0,
  });

  final String id;
  final String name;
  final String subtitle;
  final String bundleId;
  final String? url;
  final IconData icon;
  final Color accentColor;
  final int targetMode;
}

abstract final class TanghuluAppCatalog {
  static List<TanghuluAppItem> ecosystemApps(AppLocalizations l10n) => [
    TanghuluAppItem(
      id: 'browser',
      name: l10n.appBrowserName,
      subtitle: l10n.appBrowserSub,
      bundleId: 'com.never88gone.thlbrowser',
      url: "thlbrowser://web?body={'url':'https://cn.bing.com'}",
      icon: CupertinoIcons.compass_fill,
      accentColor: const Color(0xFF2B7BFF),
      targetMode: 1,
    ),
    TanghuluAppItem(
      id: 'iptv',
      name: l10n.appTvName,
      subtitle: l10n.appTvSub,
      bundleId: 'com.nevergone.huluge.iptv',
      url: 'thliptv://home',
      icon: CupertinoIcons.tv_fill,
      accentColor: const Color(0xFF34C759),
      targetMode: 2,
    ),
    TanghuluAppItem(
      id: 'pdf',
      name: l10n.appPdfName,
      subtitle: l10n.appPdfSub,
      bundleId: 'com.never88gone.thlpdf',
      url: 'thlpdf://home',
      icon: CupertinoIcons.doc_richtext,
      accentColor: const Color(0xFFFF7A2F),
      targetMode: 3,
    ),
  ];

  static List<TanghuluAppItem> tvApps(AppLocalizations l10n) => [
    TanghuluAppItem(
      id: 'appletv',
      name: 'Apple TV',
      subtitle: l10n.appAppleTvSub,
      bundleId: 'com.apple.TVWatchList',
      icon: CupertinoIcons.tv,
      accentColor: const Color(0xFFE5E7EF),
    ),
    TanghuluAppItem(
      id: 'appstore',
      name: 'App Store',
      subtitle: l10n.appStoreSub,
      bundleId: 'com.apple.TVAppStore',
      icon: CupertinoIcons.bag_fill,
      accentColor: const Color(0xFF2B8CFF),
    ),
    TanghuluAppItem(
      id: 'settings',
      name: l10n.appSettingsName,
      subtitle: l10n.appSettingsSub,
      bundleId: 'com.apple.TVSettings',
      icon: CupertinoIcons.gear_alt_fill,
      accentColor: const Color(0xFF9EA3B5),
    ),
    TanghuluAppItem(
      id: 'music',
      name: 'Apple Music',
      subtitle: l10n.appMusicSub,
      bundleId: 'com.apple.TVMusic',
      icon: CupertinoIcons.music_note_2,
      accentColor: const Color(0xFFFF375F),
    ),
    TanghuluAppItem(
      id: 'youtube',
      name: 'YouTube',
      subtitle: l10n.appYoutubeSub,
      bundleId: 'com.google.ios.youtube',
      icon: CupertinoIcons.play_rectangle_fill,
      accentColor: const Color(0xFFFF453A),
    ),
    TanghuluAppItem(
      id: 'photos',
      name: l10n.appPhotosName,
      subtitle: l10n.appPhotosSub,
      bundleId: 'com.apple.TVPhotos',
      icon: CupertinoIcons.photo_on_rectangle,
      accentColor: const Color(0xFF32ADE6),
    ),
  ];
}

/// 1:1 复刻原生截图 `03_客厅大屏多场景应用生态.png`
class ModernAppGridView extends StatelessWidget {
  const ModernAppGridView({
    super.key,
    required this.onSelectApp,
    this.isWide = false,
  });

  final void Function(TanghuluAppItem app) onSelectApp;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ecoApps = TanghuluAppCatalog.ecosystemApps(l10n);
    final systemApps = TanghuluAppCatalog.tvApps(l10n);
    final crossAxisCount = isWide ? 3 : 2;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: [
        Row(
          children: [
            const Icon(
              CupertinoIcons.sparkles,
              size: 16,
              color: DuoPalette.accentRed,
            ),
            const SizedBox(width: 6),
            Text(
              l10n.appsEcosystemHeader,
              style: const TextStyle(
                color: Color(0xFFA8ADB8),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Text(
              l10n.appsEcosystemTag,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.42),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...ecoApps.map(
          (app) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TactilePressable(
              onTap: () => onSelectApp(app),
              pressedScale: 0.97,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF191B22),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: app.accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: app.accentColor.withValues(alpha: 0.24),
                          width: 0.8,
                        ),
                      ),
                      child: Icon(app.icon, color: app.accentColor, size: 25),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            app.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.50),
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      CupertinoIcons.arrow_up_right_square,
                      color: Colors.white.withValues(alpha: 0.45),
                      size: 19,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              CupertinoIcons.square_grid_2x2_fill,
              size: 15,
              color: Colors.white.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 6),
            Text(
              l10n.appsSystemHeader,
              style: const TextStyle(
                color: Color(0xFFA8ADB8),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: systemApps.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.38,
          ),
          itemBuilder: (_, idx) {
            final app = systemApps[idx];
            return TactilePressable(
              onTap: () => onSelectApp(app),
              pressedScale: 0.96,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF191B22),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.9,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: app.accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(app.icon, color: app.accentColor, size: 20),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          app.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.48),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
