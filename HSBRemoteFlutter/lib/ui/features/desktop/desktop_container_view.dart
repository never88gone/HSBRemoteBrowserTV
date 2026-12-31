import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/app_locale.dart';
import '../../../data/protocols/desktop/desktop_host_client.dart';
import '../../../data/services/platform_bridge.dart';
import '../../../domain/models/desktop_models.dart';
import '../../../domain/models/remote_constants.dart';
import '../../core/duo_theme.dart';
import '../llm/ai_chat_page.dart';
import '../remote/widgets/modern_dpad_view.dart';
import '../remote/widgets/modern_touchpad_view.dart';

/// 1:1 复刻原生 `ModernDesktopContainerView.swift` + `ControlCenter` + `Monitor`
/// 5 段切换：触控 / 遥控 / 面板 / 监控 / 对话
class DesktopContainerView extends StatefulWidget {
  const DesktopContainerView({
    super.key,
    required this.onToggleKeyboard,
    required this.onDismiss,
  });

  final VoidCallback onToggleKeyboard;
  final VoidCallback onDismiss;

  @override
  State<DesktopContainerView> createState() => _DesktopContainerViewState();
}

class _DesktopContainerViewState extends State<DesktopContainerView> {
  int _tab = 0; // 0=触控, 1=遥控, 2=面板, 3=监控, 4=对话
  bool _directTouchEnabled = false;
  bool _isTrackpadFullscreen = false;
  double? _volDraft;
  double? _brightDraft;

  Future<void> _confirmDangerousPower(
    DesktopHostClient client, {
    required String actionKey,
    required String title,
    required String message,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuoPalette.accentRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.desktopConfirmExec),
          ),
        ],
      ),
    );
    if (ok == true) {
      client.sendPowerAction(actionKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = context.watch<DesktopHostClient>();
    final hostName = (client.currentDeviceName?.isNotEmpty == true)
        ? client.currentDeviceName!
        : context.l10n.desktopDefaultApp;
    final isMac = client.currentOsName.toLowerCase() == 'macos';
    final dotColor = client.isConnected
        ? DuoPalette.readyGreen
        : DuoPalette.accentRed;
    final l10n = context.l10n;
    final statusStr = client.isConnected
        ? l10n.desktopHostLinked(isMac ? 'macOS' : 'Windows')
        : l10n.commonOffline;

    return Column(
      children: [
        // 顶栏（圆形返回 + 状态胶囊 + 断开）
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Row(
            children: [
              IosCircleBackButton(
                onTap: () {
                  client.stopMonitor();
                  widget.onDismiss();
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: DuoPalette.cardFill,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isMac
                              ? CupertinoIcons.device_laptop
                              : CupertinoIcons.desktopcomputer,
                          size: 14,
                          color: DuoPalette.accentRed,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                hostName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      statusStr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: dotColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TactilePressable(
                onTap: widget.onToggleKeyboard,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF232530),
                  ),
                  child: const Icon(
                    CupertinoIcons.keyboard,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TactilePressable(
                onTap: widget.onDismiss,
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 24,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),

        // 5 段切换器：触控 / 遥控 / 面板 / 监控 / 对话
        if (!(_tab == 0 && _isTrackpadFullscreen)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: IosSegmentedControl<int>(
              items: [
                (0, l10n.desktopTabTouch),
                (1, l10n.desktopTabKeys),
                (2, l10n.desktopTabPanel),
                (3, l10n.desktopTabView),
                (4, l10n.desktopTabChat),
              ],
              selectedValue: _tab,
              onChanged: (next) {
                setState(() {
                  _tab = next;
                  if (next != 0) _isTrackpadFullscreen = false;
                });
                if (next == 3 && !client.isMonitoring) {
                  client.startMonitor();
                } else if (next != 3 && client.isMonitoring) {
                  client.stopMonitor();
                }
              },
            ),
          ),
          const SizedBox(height: 10),
        ],

        Expanded(
          child: switch (_tab) {
            0 => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: ModernTouchpadView(
                hintText: l10n.desktopTrackpadHint,
                isFullScreen: _isTrackpadFullscreen,
                onToggleFullScreen: () => setState(
                  () => _isTrackpadFullscreen = !_isTrackpadFullscreen,
                ),
                topActions: [
                  TouchpadQuickKey(
                    icon: CupertinoIcons.escape,
                    label: 'Esc',
                    onTap: () => client.sendKey('escape'),
                  ),
                  TouchpadQuickKey(
                    icon: Icons.keyboard_tab_rounded,
                    label: 'Tab',
                    onTap: () => client.sendKey('tab'),
                  ),
                  TouchpadQuickKey(
                    icon: CupertinoIcons.arrow_uturn_left,
                    label: context.l10n.desktopKeyUndo,
                    onTap: () => client.sendRemoteAction('undo'),
                  ),
                  TouchpadQuickKey(
                    icon: CupertinoIcons.doc_on_doc,
                    label: context.l10n.desktopKeyCopy,
                    onTap: () => client.sendRemoteAction('copy'),
                  ),
                  TouchpadQuickKey(
                    icon: CupertinoIcons.doc_on_clipboard,
                    label: context.l10n.desktopKeyPaste,
                    onTap: () => client.sendRemoteAction('paste'),
                  ),
                ],
                onPan: client.sendCursorMove,
                onPanEnd: () {},
                onDragStart: () => client.sendMouseDrag(
                  state: DragState.began,
                  dx: 0,
                  dy: 0,
                ),
                onDragUpdate: (dx, dy) => client.sendMouseDrag(
                  state: DragState.changed,
                  dx: dx,
                  dy: dy,
                ),
                onDragEnd: () => client.sendMouseDrag(
                  state: DragState.ended,
                  dx: 0,
                  dy: 0,
                ),
                onTap: (mode) {
                  if (mode == 2) {
                    client.sendMouseClick(button: 'left', count: 2);
                  } else if (mode == 3) {
                    client.sendMouseClick(button: 'right', count: 1);
                  } else {
                    client.sendMouseClick(button: 'left', count: 1);
                  }
                },
                onMiddleClick: () =>
                    client.sendMouseClick(button: 'middle', count: 1),
                onKeyboard: widget.onToggleKeyboard,
                onScroll: client.sendMouseScroll,
              ),
            ),
            1 => _buildRemotePad(client),
            2 => _buildControlCenter(client),
            3 => _buildMonitorView(client),
            _ => const AIChatPage(isAvatarMode: false),
          },
        ),
      ],
    );
  }

  Widget _buildRemotePad(DesktopHostClient client) {
    final l10n = context.l10n;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ModernDPadView(
          size: 238,
          onDirection: (dir) => client.sendRemoteAction(dir.actionName),
          onSelect: () => client.sendRemoteAction('enter'),
        ),
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: _remoteActionBtn(
                  CupertinoIcons.chevron_left,
                  l10n.desktopActionBack,
                  () => client.sendRemoteAction('escape'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _remoteActionBtn(
                  CupertinoIcons.playpause_fill,
                  l10n.desktopActionPlayPause,
                  () => client.sendRemoteAction('play_pause'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _remoteActionBtn(
                  CupertinoIcons.macwindow,
                  l10n.desktopActionDesktop,
                  () => client.sendRemoteAction('show_desktop'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _remoteActionBtn(IconData icon, String label, VoidCallback onTap) =>
      TactilePressable(
        onTap: onTap,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFF1C1D24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: Colors.white),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ),
      );

  Widget _buildControlCenter(DesktopHostClient client) {
    final l10n = context.l10n;
    final tel = client.telemetry;
    final vol = (_volDraft ?? tel.volume).clamp(0.0, 1.0);
    final bright = (_brightDraft ?? tel.brightness).clamp(0.05, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF191B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.memory_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.desktopTelemetryTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    tel.isCharging
                        ? l10n.desktopBatteryCharging(tel.batteryPercent)
                        : l10n.desktopBatteryLevel(tel.batteryPercent),
                    style: TextStyle(
                      color: tel.batteryPercent <= 20
                          ? DuoPalette.accentRed
                          : DuoPalette.readyGreen,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _metricBox(
                      l10n.desktopCpuLoad,
                      '${tel.cpuUsage.toStringAsFixed(1)}%',
                      (tel.cpuUsage / 100.0).clamp(0.0, 1.0),
                      DuoPalette.brandBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricBox(
                      l10n.desktopMemory((tel.memoryRatio * 100).round()),
                      '${_formatGB(tel.memoryUsedBytes)} / ${_formatGB(tel.memoryTotalBytes)}',
                      tel.memoryRatio.clamp(0.0, 1.0),
                      DuoPalette.warmOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _metricBox(
                      l10n.desktopDiskFree,
                      _formatGB(tel.diskFreeBytes),
                      tel.diskUsedRatio.clamp(0.0, 1.0),
                      DuoPalette.readyGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricBox(
                      l10n.desktopNetwork,
                      '↓${_formatRate(tel.netDownBps)} ↑${_formatRate(tel.netUpBps)}',
                      null,
                      DuoPalette.hawthornRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF232530),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.macwindow,
                      size: 13,
                      color: Colors.white60,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        l10n.desktopActiveApp(
                          tel.activeApp.isEmpty
                              ? l10n.desktopDefaultApp
                              : tel.activeApp,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Text(
                      l10n.desktopUptime(
                        tel.uptimeSec ~/ 3600,
                        (tel.uptimeSec % 3600) ~/ 60,
                      ),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. 音频与显示控制滑块
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF191B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.slider_horizontal_3,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.desktopAudioDisplay,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => client.setMute(!tel.muted),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF232530),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tel.muted
                            ? l10n.desktopMutedRestore
                            : l10n.desktopMuteAll,
                        style: TextStyle(
                          color: tel.muted
                              ? DuoPalette.accentRed
                              : Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    tel.muted
                        ? CupertinoIcons.speaker_slash_fill
                        : CupertinoIcons.speaker_2_fill,
                    color: DuoPalette.readyGreen,
                    size: 18,
                  ),
                  Expanded(
                    child: Slider(
                      value: vol,
                      activeColor: DuoPalette.readyGreen,
                      onChanged: (v) => setState(() => _volDraft = v),
                      onChangeEnd: (v) {
                        client.setVolume(v);
                        setState(() => _volDraft = null);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${(vol * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.sun_max_fill,
                    color: DuoPalette.brightYellow,
                    size: 18,
                  ),
                  Expanded(
                    child: Slider(
                      value: bright,
                      min: 0.05,
                      activeColor: DuoPalette.brightYellow,
                      onChanged: (v) => setState(() => _brightDraft = v),
                      onChangeEnd: (v) {
                        client.setBrightness(v);
                        setState(() => _brightDraft = null);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${(bright * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. 电源与屏幕管控（5 键，高危二次确认）
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF191B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(CupertinoIcons.power, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    l10n.desktopPowerTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _powerBtn(
                      CupertinoIcons.lock_fill,
                      l10n.desktopPowerLock,
                      DuoPalette.brandBlue,
                      () => client.sendPowerAction('lock'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _powerBtn(
                      CupertinoIcons.moon_zzz_fill,
                      l10n.desktopPowerDisplaySleep,
                      Colors.white,
                      () => client.sendPowerAction('display_sleep'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _powerBtn(
                      CupertinoIcons.bed_double_fill,
                      l10n.desktopPowerSleep,
                      DuoPalette.warmOrange,
                      () => _confirmDangerousPower(
                        client,
                        actionKey: 'sleep',
                        title: l10n.desktopConfirmSleepTitle,
                        message: l10n.desktopConfirmSleepMsg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _powerBtn(
                      CupertinoIcons.arrow_2_circlepath,
                      l10n.desktopPowerReboot,
                      DuoPalette.warmOrange,
                      () => _confirmDangerousPower(
                        client,
                        actionKey: 'reboot',
                        title: l10n.desktopConfirmRebootTitle,
                        message: l10n.desktopConfirmRebootMsg,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _powerBtn(
                      CupertinoIcons.power,
                      l10n.desktopPowerShutdown,
                      DuoPalette.accentRed,
                      () => _confirmDangerousPower(
                        client,
                        actionKey: 'shutdown',
                        title: l10n.desktopConfirmShutdownTitle,
                        message: l10n.desktopConfirmShutdownMsg,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF191B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.doc_on_clipboard_fill,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.desktopClipboardTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TactilePressable(
                      onTap: () async {
                        final data =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        final txt = data?.text ?? '';
                        if (txt.isNotEmpty) {
                          client.pushClipboardToHost(txt);
                        }
                      },
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: DuoPalette.brandBlue,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: Text(
                            l10n.desktopPushClipboard,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TactilePressable(
                      onTap: client.requestClipboardFromHost,
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF232530),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            l10n.desktopPullClipboard,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TactilePressable(
                onTap: client.requestLlmConfigSync,
                child: Container(
                  width: double.infinity,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF232530),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        CupertinoIcons.sparkles,
                        size: 14,
                        color: DuoPalette.accentRed,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.desktopSyncAiConfig,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonitorView(DesktopHostClient client) {
    final frame = client.currentMonitorFrame;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF232530),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<DesktopMonitorQualityPreset>(
                    value: client.selectedQualityPreset,
                    dropdownColor: const Color(0xFF232530),
                    style: const TextStyle(
                      color: DuoPalette.brandBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    items: DesktopMonitorQualityPreset.values
                        .map(
                          (p) =>
                              DropdownMenuItem(value: p, child: Text(p.title)),
                        )
                        .toList(),
                    onChanged: (p) {
                      if (p == null) return;
                      setState(() => client.selectedQualityPreset = p);
                      if (client.isMonitoring) client.startMonitor();
                    },
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1D24),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: client.isMonitoring
                            ? DuoPalette.readyGreen
                            : DuoPalette.warmOrange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${client.measuredMonitorFps} FPS',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: frame != null
                    ? LayoutBuilder(
                        builder: (context, constraints) => GestureDetector(
                          onTapUp: _directTouchEnabled
                              ? (details) {
                                  final w = constraints.maxWidth;
                                  final h = constraints.maxHeight;
                                  if (w > 0 && h > 0) {
                                    client.sendMonitorTouch(
                                      normX: details.localPosition.dx / w,
                                      normY: details.localPosition.dy / h,
                                    );
                                  }
                                }
                              : null,
                          child: Image.memory(
                            frame,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        ),
                      )
                    : Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (client.isMonitoring)
                              const CupertinoActivityIndicator(radius: 12),
                            const SizedBox(height: 10),
                            Text(
                              client.isMonitoring
                                  ? context.l10n.desktopMonitorWaiting
                                  : context.l10n.desktopMonitorTapToStart,
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12.5,
                              ),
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
              Expanded(
                child: TactilePressable(
                  onTap: () => setState(
                    () => _directTouchEnabled = !_directTouchEnabled,
                  ),
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: _directTouchEnabled
                          ? DuoPalette.hawthornRed
                          : const Color(0xFF232530),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _directTouchEnabled
                              ? CupertinoIcons.hand_draw_fill
                              : CupertinoIcons.eye_fill,
                          size: 15,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _directTouchEnabled
                              ? context.l10n.desktopDirectTouchOn
                              : context.l10n.desktopViewOnly,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TactilePressable(
                onTap: () async {
                  if (frame == null) return;
                  final ok = await PlatformBridge.instance.saveImageToPhotos(
                    frame,
                  );
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? context.l10n.desktopSnapshotSaved
                            : context.l10n.desktopSnapshotFailed,
                      ),
                    ),
                  );
                },
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF232530),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        CupertinoIcons.camera_fill,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        context.l10n.desktopSnapshot,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricBox(
    String title,
    String value,
    double? progress,
    Color tint,
  ) => Container(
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
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (progress != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              color: tint,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _powerBtn(
    IconData icon,
    String label,
    Color tint,
    VoidCallback onTap,
  ) => TactilePressable(
    onTap: onTap,
    child: Container(
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xFF232530),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: tint),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    ),
  );

  String _formatGB(double bytes) =>
      '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)}G';

  String _formatRate(double bps) => bps >= 1024 * 1024
      ? '${(bps / (1024 * 1024)).toStringAsFixed(1)}M/s'
      : '${(bps / 1024).toStringAsFixed(0)}K/s';
}
