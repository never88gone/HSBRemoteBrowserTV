import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../app/app_router.dart';
import '../../../data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import '../../../domain/models/remote_constants.dart';
import '../../core/duo_theme.dart';
import '../desktop/desktop_container_view.dart';
import '../iptv/iptv_panel_view.dart';
import '../pdf/pdf_panel_view.dart';
import 'widgets/connection_guide_sheet.dart';
import 'widgets/mac_os_media_remote_view.dart';
import 'widgets/modern_app_grid_view.dart';
import 'widgets/modern_dpad_view.dart';
import 'widgets/modern_touchpad_view.dart';

/// 1:1 复刻原生 `ModernRemoteContainerView.swift` 与 `01_原生双模系统遥控.png`
class RemoteContainerPage extends StatefulWidget {
  const RemoteContainerPage({super.key});

  @override
  State<RemoteContainerPage> createState() => _RemoteContainerPageState();
}

class _RemoteContainerPageState extends State<RemoteContainerPage> {
  int _selectedMainTab = 0; // 0=遥控, 1=应用生态
  int _selectedControlTab = 0; // 0=系统, 1=触控, 2=IPTV, 3=演讲
  bool _isTrackpadFullScreen = false;
  final TextEditingController _kbCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final coordinator = context.read<DualModeRemoteCoordinator>();
    coordinator.onPinPromptRequested = _showPinDialog;
    coordinator.onToast = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    };
  }

  @override
  void dispose() {
    _kbCtrl.dispose();
    super.dispose();
  }

  Future<void> _showPinDialog(String title) async {
    if (!mounted) return;
    final ctrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: ctx.l10n.remotePairCodeHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(ctx.l10n.remotePairSubmit),
          ),
        ],
      ),
    );
    if (pin != null && pin.trim().isNotEmpty && mounted) {
      await context.read<DualModeRemoteCoordinator>().submitPin(pin);
    }
  }

  Future<void> _showKeyboardSheet(DualModeRemoteCoordinator coordinator) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            0,
            12,
            MediaQuery.of(ctx).viewInsets.bottom + 14,
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1E26),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
                width: 0.9,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ctx.l10n.keyboardTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TactilePressable(
                      onTap: () {
                        if (_kbCtrl.text.isNotEmpty) {
                          _kbCtrl.text = _kbCtrl.text
                              .substring(0, _kbCtrl.text.length - 1);
                          setSheetState(() {});
                        }
                        coordinator.sendSpecialKey(SpecialKey.backspace);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B2D38),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.delete_left_fill,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ctx.l10n.keyboardDel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        size: 22,
                        color: Colors.white.withValues(alpha: 0.42),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF13151B),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: TextField(
                          controller: _kbCtrl,
                          autofocus: true,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                          onSubmitted: (val) {
                            coordinator.sendTextInput(val);
                            coordinator.sendSpecialKey(SpecialKey.enter);
                            _kbCtrl.clear();
                            Navigator.pop(ctx);
                          },
                          decoration: InputDecoration(
                            hintText: ctx.l10n.keyboardHint,
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(alpha: 0.36),
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_kbCtrl.text.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.trash,
                          size: 18,
                          color: DuoPalette.accentRed,
                        ),
                        onPressed: () {
                          _kbCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                    const SizedBox(width: 8),
                    TactilePressable(
                      onTap: () {
                        if (_kbCtrl.text.isNotEmpty) {
                          coordinator.sendTextInput(_kbCtrl.text);
                        }
                        coordinator.sendSpecialKey(SpecialKey.enter);
                        _kbCtrl.clear();
                        Navigator.pop(ctx);
                      },
                      child: const Icon(
                        CupertinoIcons.arrow_up_circle_fill,
                        size: 32,
                        color: DuoPalette.accentRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final item in [
                      (ctx.l10n.keyboardDel, SpecialKey.backspace),
                      (ctx.l10n.keyboardSpace, SpecialKey.space),
                      ('ESC', SpecialKey.escape),
                      (ctx.l10n.keyboardEnter, SpecialKey.enter),
                    ]) ...[
                      if (item.$2 != SpecialKey.backspace)
                        const SizedBox(width: 8),
                      Expanded(
                        child: TactilePressable(
                          onTap: () => coordinator.sendSpecialKey(item.$2),
                          child: Container(
                            height: 36,
                            decoration: BoxDecoration(
                              color: item.$2 == SpecialKey.enter
                                  ? DuoPalette.accentRed.withValues(alpha: 0.22)
                                  : const Color(0xFF282A33),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                item.$1,
                                style: TextStyle(
                                  color: item.$2 == SpecialKey.enter
                                      ? DuoPalette.accentRed
                                      : Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<DualModeRemoteCoordinator>();

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: coordinator.isTargetDesktopHost
              ? DesktopContainerView(
                  onToggleKeyboard: () => _showKeyboardSheet(coordinator),
                  onDismiss: () {
                    coordinator.disconnectAll();
                    Navigator.of(context).pop();
                  },
                )
              : coordinator.isTargetMac
              ? Column(
                  children: [
                    _buildCompactTopBar(coordinator),
                    Expanded(
                      child: MacOSMediaRemoteView(
                        deviceName: coordinator.targetDeviceName,
                      ),
                    ),
                  ],
                )
              : _buildTVRemoteBody(coordinator),
        ),
      ),
    );
  }

  /// 1:1 复刻原生 `ModernRemoteStatusTopBar.swift`
  Widget _buildCompactTopBar(DualModeRemoteCoordinator coordinator) {
    final l10n = context.l10n;
    final browserColor = coordinator.isBrowserConnected
        ? DuoPalette.readyGreen
        : (coordinator.isBrowserReconnecting
              ? DuoPalette.warmOrange
              : Colors.grey);
    final browserText = coordinator.isBrowserConnected
        ? l10n.remoteStatusTv(
            coordinator.browserDeviceName.isEmpty
                ? l10n.commonReady
                : coordinator.browserDeviceName,
          )
        : (coordinator.isBrowserReconnecting
              ? l10n.remoteStatusTv(l10n.commonLinking)
              : l10n.remoteStatusTv(l10n.commonOffline));

    final sysColor = coordinator.isNativeConnected
        ? DuoPalette.readyGreen
        : Colors.grey;
    final sysText = coordinator.isNativeConnected
        ? l10n.remoteStatusSys(
            coordinator.targetDeviceName.isEmpty
                ? l10n.commonReady
                : coordinator.targetDeviceName,
          )
        : l10n.remoteStatusSys(l10n.commonOffline);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(
        children: [
          TactilePressable(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: DuoPalette.cardElevated.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.back, size: 13, color: Colors.white),
                  const SizedBox(width: 2),
                  Text(
                    l10n.commonBack,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: GestureDetector(
                    onTap: () {
                      if (coordinator.isBrowserConnected) {
                        _showBrowserManageSheet(coordinator);
                      } else {
                        showConnectionGuideSheet(
                          context,
                          type: ConnectionGuideType.browser,
                          onPrimaryAction: () =>
                              Navigator.of(context).pushNamed(AppRoutes.scanner),
                        );
                      }
                    },
                    child: DuoStatusBadge(
                      label: browserText,
                      color: browserColor,
                      showDot: true,
                      activeText: coordinator.isBrowserConnected,
                      fontSize: 10.8,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: GestureDetector(
                    onTap: () => showConnectionGuideSheet(
                      context,
                      type: ConnectionGuideType.system,
                      onPrimaryAction: coordinator.startAutoDiscoveryAndConnect,
                    ),
                    child: DuoStatusBadge(
                      label: sysText,
                      color: sysColor,
                      showDot: true,
                      activeText: coordinator.isNativeConnected,
                      fontSize: 10.8,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TactilePressable(
            onTap: () => _showKeyboardSheet(coordinator),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: DuoPalette.cardElevated.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Icon(
                CupertinoIcons.keyboard,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTVRemoteBody(DualModeRemoteCoordinator coordinator) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide =
            constraints.maxWidth >= DuoMetrics.wideBreakpoint &&
            !_isTrackpadFullScreen;
        if (isWide) {
          return _buildWideDualRemoteBody(coordinator, constraints.maxWidth);
        }
        return _buildCompactRemoteBody(coordinator);
      },
    );
  }

  Widget _buildWideDualRemoteBody(
    DualModeRemoteCoordinator coordinator,
    double totalWidth,
  ) {
    final colWidth = DuoMetrics.columnWidth(totalWidth);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DuoMetrics.outerPadding,
        6,
        DuoMetrics.trailingPadding,
        12,
      ),
      child: Column(
        children: [
          _buildCompactTopBar(coordinator),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: colWidth,
                  child: _buildSystemWheelPanel(coordinator),
                ),
                const SizedBox(width: DuoMetrics.columnGap),
                Expanded(
                  child: Column(
                    children: [
                      IosSegmentedControl<int>(
                        items: [
                          (1, context.l10n.remoteTabTouch),
                          (2, context.l10n.remoteTabIptv),
                          (3, context.l10n.remoteTabPdf),
                          (4, context.l10n.remoteTabApps),
                        ],
                        selectedValue: _selectedControlTab == 0
                            ? 1
                            : _selectedControlTab,
                        onChanged: (v) =>
                            setState(() => _selectedControlTab = v),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: switch (_selectedControlTab) {
                          2 => const IPTVPanelView(isWide: true),
                          3 => const PDFPanelView(isWide: true),
                          4 => ModernAppGridView(
                            isWide: true,
                            onSelectApp: (app) {
                              coordinator.launchApp(
                                bundleId: app.bundleId,
                                url: app.url,
                              );
                              setState(
                                () => _selectedControlTab = app.targetMode == 0
                                    ? 1
                                    : app.targetMode,
                              );
                            },
                          ),
                          _ => _buildTouchpad(coordinator),
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactRemoteBody(DualModeRemoteCoordinator coordinator) {
    return Column(
      children: [
        if (!_isTrackpadFullScreen) ...[
          _buildCompactTopBar(coordinator),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: IosSegmentedControl<int>(
              items: [
                (0, context.l10n.remoteTabMain),
                (1, context.l10n.remoteTabApps),
              ],
              selectedValue: _selectedMainTab,
              onChanged: (v) => setState(() => _selectedMainTab = v),
            ),
          ),
          if (_selectedMainTab == 0) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: IosSegmentedControl<int>(
                items: [
                  (0, context.l10n.remoteTabSystem),
                  (1, context.l10n.remoteTabTouch),
                  (2, context.l10n.remoteTabIptv),
                  (3, context.l10n.remoteTabPdf),
                ],
                selectedValue: _selectedControlTab,
                onChanged: (v) => setState(() => _selectedControlTab = v),
              ),
            ),
            if (!coordinator.isBrowserConnected) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TactilePressable(
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.scanner),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: DuoPalette.cardFill.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: DuoPalette.accentRed,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            coordinator.isBrowserReconnecting
                                ? context.l10n.remotePairReconnecting
                                : context.l10n.remotePairPrompt,
                            maxLines: 2,
                            style: TextStyle(
                              color: coordinator.isBrowserReconnecting
                                  ? DuoPalette.warmOrange
                                  : Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Icon(
                          CupertinoIcons.chevron_right,
                          size: 12,
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 8),
        ],
        Expanded(
          child: _selectedMainTab == 1
              ? ModernAppGridView(
                  onSelectApp: (app) {
                    coordinator.launchApp(bundleId: app.bundleId, url: app.url);
                    setState(() {
                      _selectedControlTab = app.targetMode;
                      _selectedMainTab = 0;
                    });
                  },
                )
              : switch (_selectedControlTab) {
                  0 => _buildSystemWheelPanel(coordinator),
                  1 => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: _buildTouchpad(coordinator),
                  ),
                  2 => const IPTVPanelView(),
                  _ => const PDFPanelView(),
                },
        ),
      ],
    );
  }

  Widget _buildTouchpad(DualModeRemoteCoordinator coordinator) {
    return ModernTouchpadView(
      isSystemMode: coordinator.isTouchpadSystemOverride,
      onToggleSystemMode: () => coordinator.setTouchpadSystemOverride(
        !coordinator.isTouchpadSystemOverride,
      ),
      isFullScreen: _isTrackpadFullScreen,
      onToggleFullScreen: () =>
          setState(() => _isTrackpadFullScreen = !_isTrackpadFullScreen),
      onPan: coordinator.sendCursorPan,
      onPanEnd: coordinator.endCursorPanSession,
      onTap: (mode) => coordinator.sendTap(mode: mode),
      onScroll: coordinator.sendScroll,
      onBack: () => coordinator.sendPageAction(PageAction.back),
      onForward: () => coordinator.sendPageAction(PageAction.forward),
      onReload: () => coordinator.sendPageAction(PageAction.reload),
      onHome: () => coordinator.sendPageAction(PageAction.home),
      onZoom: () => coordinator.sendZoom(1.25),
    );
  }

  /// 1:1 复刻原生 `ModernSystemRemoteView.swift` 轮盘 + 一体化 Control Island
  Widget _buildSystemWheelPanel(DualModeRemoteCoordinator coordinator) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpadSize = (constraints.maxHeight * 0.42).clamp(210.0, 272.0);
        final isAwake = coordinator.isNativeConnected;

        return Column(
          children: [
            const Spacer(flex: 1),
            ModernDPadView(
              size: dpadSize,
              onDirection: coordinator.sendDPad,
              onSelect: coordinator.sendSelect,
              onLongPressSelect: () =>
                  coordinator.sendSelect(action: KeyAction.press),
            ),
            const Spacer(flex: 2),
            // 一体化控制岛 (Control Island)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF17181E),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 第 1 行：快退 10s / 播放暂停 (朱砂红高亮) / 快进 10s
                  Row(
                    children: [
                      Expanded(
                        child: _mediaPill(
                          icon: Icons.replay_10_rounded,
                          label: context.l10n.remoteSeekBack10,
                          onTap: () => coordinator.sendDPad(DPadDirection.left),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _mediaPill(
                          icon: Icons.play_arrow_rounded,
                          secondaryIcon: Icons.pause_rounded,
                          label: context.l10n.remotePlayPauseLines,
                          isPrimary: true,
                          onTap: () =>
                              coordinator.sendSystemKey(SystemKey.playPause),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _mediaPill(
                          icon: Icons.forward_10_rounded,
                          label: context.l10n.remoteSeekForward10,
                          onTap: () =>
                              coordinator.sendDPad(DPadDirection.right),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // 第 2 行：桌面 / 返回 / 静音 / 待机 (4 个精致圆形按钮)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _islandRoundBtn(
                        icon: CupertinoIcons.house_fill,
                        label: context.l10n.remoteHome,
                        onTap: () => coordinator.sendSystemKey(SystemKey.home),
                      ),
                      _islandRoundBtn(
                        icon: CupertinoIcons.arrow_uturn_left,
                        label: context.l10n.commonBack,
                        onTap: () => coordinator.sendSystemKey(SystemKey.menu),
                      ),
                      _islandRoundBtn(
                        icon: CupertinoIcons.speaker_slash_fill,
                        label: context.l10n.remoteMute,
                        onTap: () => coordinator.sendSystemKey(SystemKey.mute),
                      ),
                      _islandRoundBtn(
                        icon: CupertinoIcons.power,
                        label: isAwake
                            ? context.l10n.remoteSleep
                            : context.l10n.remoteWake,
                        iconColor: isAwake
                            ? Colors.white
                            : DuoPalette.readyGreen,
                        onTap: () => coordinator.sendSystemKey(SystemKey.power),
                        onLongPress: coordinator.wakeCurrentDevice,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // 第 3 行：宽大硬件音量调节键
                  Row(
                    children: [
                      Expanded(
                        child: _volumePill(
                          icon: CupertinoIcons.speaker_1_fill,
                          label: context.l10n.remoteVolDown,
                          onTap: () =>
                              coordinator.sendSystemKey(SystemKey.volumeDown),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _volumePill(
                          icon: CupertinoIcons.speaker_3_fill,
                          label: context.l10n.remoteVolUp,
                          onTap: () =>
                              coordinator.sendSystemKey(SystemKey.volumeUp),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }

  Widget _mediaPill({
    required IconData icon,
    IconData? secondaryIcon,
    required String label,
    bool isPrimary = false,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: isPrimary
              ? DuoPalette.accentRed.withValues(alpha: 0.22)
              : const Color(0xFF23242C),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: isPrimary
                ? DuoPalette.accentRed.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.06),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: isPrimary ? 18 : 17,
              color: isPrimary ? DuoPalette.accentRed : Colors.white,
            ),
            if (secondaryIcon != null)
              Icon(secondaryIcon, size: 15, color: DuoPalette.accentRed),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isPrimary
                      ? DuoPalette.accentRed
                      : Colors.white.withValues(alpha: 0.92),
                  fontSize: isPrimary ? 11.5 : 12,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _islandRoundBtn({
    required IconData icon,
    required String label,
    Color iconColor = Colors.white,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    return TactilePressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF23242C),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1.0,
              ),
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _volumePill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF23242C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBrowserManageSheet(
    DualModeRemoteCoordinator coordinator,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1B23),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.refresh),
              title: Text(ctx.l10n.remoteManageReconnect),
              onTap: () {
                Navigator.pop(ctx);
                coordinator.screenClient.refreshConnection();
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner_rounded),
              title: Text(ctx.l10n.remoteManageRescan),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).pushNamed(AppRoutes.scanner);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.link_off_rounded,
                color: DuoPalette.accentRed,
              ),
              title: Text(
                ctx.l10n.remoteManageDisconnect,
                style: const TextStyle(color: DuoPalette.accentRed),
              ),
              onTap: () {
                Navigator.pop(ctx);
                coordinator.screenClient.disconnect(userInitiated: true);
              },
            ),
          ],
        ),
      ),
    );
  }
}
