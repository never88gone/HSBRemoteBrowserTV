import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/app_locale.dart';
import '../../../../data/protocols/mac_airplay/mac_media_command_dispatcher.dart';
import '../../../core/duo_theme.dart';

/// 1:1 复刻原生 `MacOSMediaRemoteView.swift`
class MacOSMediaRemoteView extends StatefulWidget {
  const MacOSMediaRemoteView({
    super.key,
    required this.deviceName,
    this.onDisconnect,
  });

  final String deviceName;
  final VoidCallback? onDisconnect;

  @override
  State<MacOSMediaRemoteView> createState() => _MacOSMediaRemoteViewState();
}

class _MacOSMediaRemoteViewState extends State<MacOSMediaRemoteView> {
  double _volume = 0.65;

  Future<void> _send(String action) async {
    await MacMediaCommandDispatcher.dispatchCommand(action);
    if (!mounted) return;
    setState(() {
      if (action == 'volume_up') {
        _volume = (_volume + 0.08).clamp(0.0, 1.0);
      } else if (action == 'volume_down') {
        _volume = (_volume - 0.08).clamp(0.0, 1.0);
      }
    });
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.macHelpTitle),
        content: Text(ctx.l10n.macHelpBody),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DuoPalette.accentRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.commonOk),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = MacMediaCommandDispatcher.isPlaying;
    final muted = MacMediaCommandDispatcher.isMuted;
    const wavePattern = <double>[
      6,
      14,
      22,
      10,
      18,
      24,
      12,
      20,
      8,
      16,
      22,
      10,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        children: [
          // 顶部信息与帮助
          Row(
            children: [
              const Icon(
                CupertinoIcons.desktopcomputer,
                size: 15,
                color: DuoPalette.hawthornRed,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.deviceName.isEmpty ? 'Mac' : widget.deviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _showHelpDialog,
                child: DuoStatusBadge(
                  label: context.l10n.macAirPlayDirect,
                  color: DuoPalette.readyGreen,
                  showDot: true,
                ),
              ),
            ],
          ),
          const Spacer(flex: 1),

          // 核心媒体音乐声波与黑胶圆盘视觉卡片
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        DuoPalette.hawthornRed.withValues(alpha: 0.25),
                        Colors.black.withValues(alpha: 0.45),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 1.4,
                    ),
                  ),
                  child: Icon(
                    CupertinoIcons.music_note,
                    size: 56,
                    color: isPlaying
                        ? DuoPalette.hawthornRed
                        : Colors.white.withValues(alpha: 0.36),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 26,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < wavePattern.length; i++)
                        Container(
                          width: 3.5,
                          height: isPlaying ? wavePattern[i] : 4.0,
                          margin: const EdgeInsets.symmetric(horizontal: 2.2),
                          decoration: BoxDecoration(
                            color: isPlaying
                                ? DuoPalette.hawthornRed.withValues(alpha: 0.85)
                                : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isPlaying
                      ? context.l10n.macPlayingStatus
                      : context.l10n.macIdleStatus,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const Spacer(flex: 1),

          // 核心 5 键播放控制排组
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _circleBtn(Icons.replay_10_rounded, 44, () => _send('backward')),
              _circleBtn(
                CupertinoIcons.backward_fill,
                50,
                () => _send('previous'),
              ),
              TactilePressable(
                onTap: () => _send('play_pause'),
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: DuoPalette.hawthornRed,
                    boxShadow: [
                      BoxShadow(
                        color: DuoPalette.hawthornRed.withValues(alpha: 0.42),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isPlaying
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
              _circleBtn(CupertinoIcons.forward_fill, 50, () => _send('next')),
              _circleBtn(Icons.forward_10_rounded, 44, () => _send('forward')),
            ],
          ),

          const Spacer(flex: 1),

          // 底部硬件音量刻度推槽 + 静音岛
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                _volBtn(
                  CupertinoIcons.speaker_1_fill,
                  () => _send('volume_down'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: muted ? 0.0 : _volume,
                      minHeight: 7,
                      color: muted ? Colors.grey : DuoPalette.hawthornRed,
                      backgroundColor: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _volBtn(
                  CupertinoIcons.speaker_3_fill,
                  () => _send('volume_up'),
                ),
                const SizedBox(width: 8),
                _volBtn(
                  muted
                      ? CupertinoIcons.speaker_slash_fill
                      : CupertinoIcons.speaker_2_fill,
                  () => _send('mute'),
                  highlight: muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                CupertinoIcons.checkmark_shield_fill,
                size: 13,
                color: DuoPalette.readyGreen,
              ),
              const SizedBox(width: 5),
              Text(
                context.l10n.macZeroInstallHint,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleBtn(IconData icon, double size, VoidCallback onTap) =>
      TactilePressable(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: size > 46 ? 0.12 : 0.08),
          ),
          child: Icon(icon, size: size > 46 ? 20 : 18, color: Colors.white),
        ),
      );

  Widget _volBtn(IconData icon, VoidCallback onTap, {bool highlight = false}) =>
      TactilePressable(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 38,
          decoration: BoxDecoration(
            color: highlight
                ? DuoPalette.hawthornRed.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 16,
            color: highlight ? DuoPalette.hawthornRed : Colors.white,
          ),
        ),
      );
}
