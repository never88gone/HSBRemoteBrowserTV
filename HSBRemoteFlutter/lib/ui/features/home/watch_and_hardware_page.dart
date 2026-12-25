import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../../core/duo_theme.dart';
import '../remote/widgets/connection_guide_sheet.dart';
import '../remote/widgets/modern_app_grid_view.dart';

/// 1:1 复刻原生 `ModernWatchAndHardwareView.swift`
class WatchAndHardwarePage extends StatefulWidget {
  const WatchAndHardwarePage({super.key});

  @override
  State<WatchAndHardwarePage> createState() => _WatchAndHardwarePageState();
}

class _WatchAndHardwarePageState extends State<WatchAndHardwarePage> {
  bool _watchSyncEnabled = true;
  bool _tvScanEnabled = true;

  Future<void> _editDailyGoal(DualModeRemoteCoordinator coordinator) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: '${coordinator.dailyTargetCount}');
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.watchGoalDialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.watchGoalDialogDesc,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.62),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: '100'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuoPalette.accentRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: Text(l10n.watchGoalSave),
          ),
        ],
      ),
    );
    if (res != null && res > 0 && mounted) {
      coordinator.setDailyTargetCount(res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final coordinator = context.watch<DualModeRemoteCoordinator>();
    final ecoApps = TanghuluAppCatalog.ecosystemApps(l10n);

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Column(
            children: [
              IosSubpageHeader(title: l10n.watchPageTitle),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        Platform.isIOS ? l10n.watchHintIos : l10n.watchHintOther,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.56),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _statusToggleCard(
                      title: Platform.isIOS
                          ? l10n.watchSyncEngineIos
                          : l10n.watchSyncEngineOther,
                      value: coordinator.watchStatusText,
                      valueColor: Colors.white,
                      valueBool: _watchSyncEnabled,
                      onChanged: (v) => setState(() => _watchSyncEnabled = v),
                    ),
                    const SizedBox(height: 10),
                    _statusToggleCard(
                      title: l10n.watchTvLinkTitle,
                      value: coordinator.isNativeConnected
                          ? l10n.watchTvLinkConnected(coordinator.targetDeviceName)
                          : l10n.watchTvLinkOffline,
                      valueColor: coordinator.isNativeConnected
                          ? DuoPalette.readyGreen
                          : Colors.white,
                      valueBool: _tvScanEnabled,
                      onTapCard: () {
                        if (coordinator.isNativeConnected) {
                          Navigator.of(context).pushNamed(AppRoutes.remote);
                        } else {
                          showConnectionGuideSheet(
                            context,
                            type: ConnectionGuideType.system,
                            onPrimaryAction:
                                coordinator.startAutoDiscoveryAndConnect,
                          );
                        }
                      },
                      onChanged: (v) {
                        setState(() => _tvScanEnabled = v);
                        if (v) coordinator.startAutoDiscoveryAndConnect();
                      },
                    ),
                    const SizedBox(height: 10),
                    TactilePressable(
                      onTap: () => _editDailyGoal(coordinator),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF191B22),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  l10n.watchLatestAction,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  l10n.watchActionsProgress(
                                    coordinator.dailyActionCount,
                                    coordinator.dailyTargetCount,
                                  ),
                                  style: const TextStyle(
                                    color: DuoPalette.accentRed,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.watchWaitingSignal,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF191B22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                CupertinoIcons.waveform_path_ecg,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                Platform.isIOS
                                    ? l10n.watchGesturesTitleIos
                                    : l10n.watchGesturesTitleOther,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: DuoPalette.readyGreen,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.watchActive,
                                style: const TextStyle(
                                  color: DuoPalette.readyGreen,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _metricBox(
                                  l10n.watchMetricLatency,
                                  '< 5ms',
                                  DuoPalette.readyGreen,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _metricBox(
                                  l10n.watchMetricProtocol,
                                  Platform.isIOS ? 'WCSession' : 'TLS-PSK',
                                  DuoPalette.brandBlue,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _metricBox(
                                  l10n.watchMetricSync,
                                  l10n.watchMetricFull,
                                  DuoPalette.warmOrange,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            Platform.isIOS
                                ? l10n.watchGesturesDescIos
                                : l10n.watchGesturesDescOther,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.54),
                              fontSize: 11.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF191B22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                CupertinoIcons.tv_fill,
                                size: 15,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.watchEcosystemTitle,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                l10n.watchQuickLaunch,
                                style: const TextStyle(
                                  color: DuoPalette.accentRed,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              for (var i = 0; i < ecoApps.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _appTile(ecoApps[i], coordinator),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF191B22),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.antenna_radiowaves_left_right,
                            size: 22,
                            color: DuoPalette.readyGreen,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.watchRadarTitle,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  l10n.watchRadarDesc,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.54),
                                    fontSize: 11.5,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          TactilePressable(
                            onTap: coordinator.startAutoDiscoveryAndConnect,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                CupertinoIcons.refresh,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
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

  Widget _statusToggleCard({
    required String title,
    required String value,
    required Color valueColor,
    required bool valueBool,
    required ValueChanged<bool> onChanged,
    VoidCallback? onTapCard,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF191B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapCard,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    maxLines: 2,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          CupertinoSwitch(
            value: valueBool,
            activeTrackColor: DuoPalette.hawthornRed,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _metricBox(String title, String value, Color tint) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFF232530),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.46),
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          style: TextStyle(
            color: tint,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _appTile(TanghuluAppItem app, DualModeRemoteCoordinator coordinator) {
    return TactilePressable(
      onTap: () {
        coordinator.launchApp(bundleId: app.bundleId, url: app.url);
        Navigator.of(context).pushNamed(AppRoutes.remote);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF232530),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: app.accentColor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(app.icon, size: 20, color: app.accentColor),
            ),
            const SizedBox(height: 6),
            Text(
              app.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
