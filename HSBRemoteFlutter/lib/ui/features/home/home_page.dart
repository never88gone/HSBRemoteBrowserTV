import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../../../domain/models/discovered_device.dart';
import '../../core/duo_theme.dart';

/// 1:1 复刻原生 `ModernHomeView.swift` 设备中枢首页
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DualModeRemoteCoordinator>().startAutoDiscoveryAndConnect();
      }
    });
  }

  Future<void> _connectAndEnter(DiscoveredDevice device) async {
    final coordinator = context.read<DualModeRemoteCoordinator>();
    await coordinator.connectToDevice(device);
    if (!mounted) return;
    Navigator.of(context).pushNamed(AppRoutes.remote);
  }

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<DualModeRemoteCoordinator>();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.appTitle),
        automaticallyImplyLeading: false,
      ),
      body: AuroraBackground(
        child: RefreshIndicator(
          color: DuoPalette.hawthornRed,
          onRefresh: () => coordinator.startAutoDiscoveryAndConnect(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= DuoMetrics.wideBreakpoint;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isWide ? DuoMetrics.outerPadding : 16,
                  14,
                  isWide ? DuoMetrics.trailingPadding : 16,
                  24,
                ),
                child: isWide
                    ? _buildWideLayout(coordinator, constraints.maxWidth)
                    : _buildNarrowLayout(coordinator),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    DualModeRemoteCoordinator coordinator,
    double totalWidth,
  ) {
    final colWidth = DuoMetrics.columnWidth(totalWidth);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: colWidth,
          child: Column(
            children: [
              _buildActionHubCard(),
              const SizedBox(height: 14),
              _buildWatchAndHardwareCard(coordinator),
            ],
          ),
        ),
        const SizedBox(width: DuoMetrics.columnGap),
        SizedBox(
          width: colWidth,
          child: _buildDiscoveredDevicesCard(coordinator, minHeight: 330),
        ),
      ],
    );
  }

  Widget _buildNarrowLayout(DualModeRemoteCoordinator coordinator) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildActionHubCard(),
        const SizedBox(height: 14),
        _buildDiscoveredDevicesCard(coordinator, minHeight: 220),
        const SizedBox(height: 14),
        _buildWatchAndHardwareCard(coordinator),
      ],
    );
  }

  /// 全能大屏快捷控制台（1:1 复刻原生 `duoActionHubCard`）
  Widget _buildActionHubCard() {
    final l10n = context.l10n;
    return DuoCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.homeQuickControlCenter,
            style: const TextStyle(
              color: DuoPalette.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.remote),
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: DuoPalette.accentRed.withValues(alpha: 0.20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: DuoPalette.accentRed.withValues(alpha: 0.45),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.device_phone_portrait,
                    size: 19,
                    color: DuoPalette.accentRed,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.homeOpenDualRemote,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 14,
                    color: DuoPalette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _quickTile(
                icon: Icons.qr_code_scanner_rounded,
                title: l10n.homeScanQr,
                color: DuoPalette.brandBlue,
                onTap: () => Navigator.of(context).pushNamed(AppRoutes.scanner),
              ),
              const SizedBox(width: 8),
              _quickTile(
                icon: Icons.record_voice_over_rounded,
                title: l10n.homeAiChat,
                color: DuoPalette.hawthornRed,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.aiAvatarChat),
              ),
              const SizedBox(width: 8),
              _quickTile(
                icon: Icons.memory_rounded,
                title: l10n.homeAiModels,
                color: DuoPalette.warmOrange,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.aiModelCenter),
              ),
              const SizedBox(width: 8),
              _quickTile(
                icon: CupertinoIcons.gear_solid,
                title: l10n.homeSettings,
                color: DuoPalette.silverInactive,
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.settings),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickTile({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        child: Container(
          height: 76,
          decoration: BoxDecoration(
            color: DuoPalette.cardElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DuoPalette.stroke, width: 0.9),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 8),
              Text(
                title,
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
      ),
    );
  }

  /// 大屏与桌面终端（1:1 复刻原生 `discoveredDevicesCard`）
  Widget _buildDiscoveredDevicesCard(
    DualModeRemoteCoordinator coordinator, {
    required double minHeight,
  }) {
    final l10n = context.l10n;
    final devices = coordinator.discoveredDevices;

    return DuoCard(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.homeDevicesTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: DuoPalette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (coordinator.isScanning) ...[
                        const SizedBox(width: 8),
                        const CupertinoActivityIndicator(
                          radius: 7,
                          color: DuoPalette.hawthornRed,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.homeDevicesAvailable(devices.length),
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                TactilePressable(
                  onTap: () => coordinator.startAutoDiscoveryAndConnect(),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: DuoPalette.cardElevated,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.refresh,
                      size: 13.5,
                      color: DuoPalette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (devices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 34),
                child: Column(
                  children: [
                    const Icon(
                      Icons.tv_rounded,
                      size: 32,
                      color: DuoPalette.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.homeScanningHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: DuoPalette.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.homeScanningSubHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: DuoPalette.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () => _showManualConnectDialog(coordinator),
                      icon: const Icon(Icons.add_link_rounded, size: 16),
                      label: Text(l10n.homeConnectByIp),
                    ),
                  ],
                ),
              )
            else
              ...devices.map((dev) => _buildDeviceRow(coordinator, dev)),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceRow(
    DualModeRemoteCoordinator coordinator,
    DiscoveredDevice dev,
  ) {
    final isComputer = dev.isDesktopHost || dev.isMacDevice;
    final tint = isComputer ? DuoPalette.brandBlue : DuoPalette.hawthornRed;
    final icon = switch (dev.kind) {
      HSBDeviceKind.appleTV => Icons.tv_rounded,
      HSBDeviceKind.androidTV => Icons.live_tv_rounded,
      HSBDeviceKind.browserTV => Icons.public_rounded,
      HSBDeviceKind.macAirPlay => Icons.laptop_mac_rounded,
      HSBDeviceKind.desktopHost => Icons.desktop_windows_rounded,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TactilePressable(
        onTap: () => _connectAndEnter(dev),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: DuoPalette.cardElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: coordinator.currentTarget?.id == dev.id
                  ? DuoPalette.hawthornRed.withValues(alpha: 0.55)
                  : DuoPalette.stroke,
              width: 0.9,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dev.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: DuoPalette.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_localizedDeviceKind(context, dev)} · ${dev.host}:${dev.port}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: DuoPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_right,
                size: 13.5,
                color: DuoPalette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 穿戴联动与硬件设置（1:1 复刻原生 `watchAndHardwareEntryCard`）
  String _localizedDeviceKind(BuildContext context, DiscoveredDevice dev) {
    final l10n = context.l10n;
    return switch (dev.kind) {
      HSBDeviceKind.appleTV => l10n.deviceKindAppleTv,
      HSBDeviceKind.androidTV => l10n.deviceKindAndroidTv,
      HSBDeviceKind.browserTV => l10n.deviceKindBrowserTv,
      HSBDeviceKind.macAirPlay => l10n.deviceKindMacAirPlay,
      HSBDeviceKind.desktopHost => l10n.deviceKindDesktopHost,
    };
  }

  Widget _buildWatchAndHardwareCard(DualModeRemoteCoordinator coordinator) {
    final l10n = context.l10n;
    return DuoCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.watchAndHardware),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: DuoPalette.hawthornRed.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.watch_rounded,
              color: DuoPalette.hawthornRed,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.homeWearableHardware,
                  style: const TextStyle(
                    color: DuoPalette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n.homeWearableSummary(
                    coordinator.dailyActionCount,
                    coordinator.dailyTargetCount,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            CupertinoIcons.chevron_right,
            size: 13.5,
            color: DuoPalette.textMuted,
          ),
        ],
      ),
    );
  }

  Future<void> _showManualConnectDialog(
    DualModeRemoteCoordinator coordinator,
  ) async {
    final l10n = context.l10n;
    final hostCtrl = TextEditingController();
    final portCtrl = TextEditingController(text: '6466');
    var kind = HSBDeviceKind.androidTV;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l10n.homeConnectByIp),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<HSBDeviceKind>(
                initialValue: kind,
                decoration: InputDecoration(labelText: l10n.homeDeviceType),
                items: [
                  const DropdownMenuItem(
                    value: HSBDeviceKind.androidTV,
                    child: Text('Android TV (6466)'),
                  ),
                  const DropdownMenuItem(
                    value: HSBDeviceKind.appleTV,
                    child: Text('Apple TV (49152)'),
                  ),
                  DropdownMenuItem(
                    value: HSBDeviceKind.desktopHost,
                    child: Text(l10n.homeDesktopHostPort),
                  ),
                  DropdownMenuItem(
                    value: HSBDeviceKind.macAirPlay,
                    child: Text(l10n.homeMacAirPlayPort),
                  ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    kind = v;
                    portCtrl.text = switch (v) {
                      HSBDeviceKind.androidTV => '6466',
                      HSBDeviceKind.appleTV => '49152',
                      HSBDeviceKind.desktopHost => '56890',
                      HSBDeviceKind.macAirPlay => '7000',
                      HSBDeviceKind.browserTV => '56789',
                    };
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hostCtrl,
                decoration: InputDecoration(
                  labelText: l10n.homeIpAddress,
                  hintText: l10n.homeIpHint,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: portCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.homePort),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.commonConnect),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && hostCtrl.text.trim().isNotEmpty) {
      final host = hostCtrl.text.trim();
      final port = int.tryParse(portCtrl.text.trim()) ?? 6466;
      await _connectAndEnter(
        DiscoveredDevice(
          id: 'manual:${kind.name}:$host:$port',
          name: host,
          host: host,
          port: port,
          modelName: kind.name,
          kind: kind,
        ),
      );
    }
  }
}
