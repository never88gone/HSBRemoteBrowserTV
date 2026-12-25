import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../app/app_locale.dart';
import '../../../core/duo_theme.dart';

/// 1:1 复刻原生 `ModernTouchpadView.swift` 与 `02_5.5x微操触控板与实时键盘.png`
class ModernTouchpadView extends StatefulWidget {
  const ModernTouchpadView({
    super.key,
    required this.onPan,
    required this.onPanEnd,
    required this.onTap,
    required this.onScroll,
    this.isSystemMode = false,
    this.onToggleSystemMode,
    this.onToggleFullScreen,
    this.isFullScreen = false,
    this.hintText,
    this.onBack,
    this.onForward,
    this.onReload,
    this.onHome,
    this.onZoom,
  });

  final void Function(double dx, double dy) onPan;
  final VoidCallback onPanEnd;
  final void Function(int mode) onTap; // 1=左键, 2=双击, 3=双指右键
  final void Function(double dx, double dy) onScroll;
  final bool isSystemMode;
  final VoidCallback? onToggleSystemMode;
  final VoidCallback? onToggleFullScreen;
  final bool isFullScreen;
  final String? hintText;
  final VoidCallback? onBack;
  final VoidCallback? onForward;
  final VoidCallback? onReload;
  final VoidCallback? onHome;
  final VoidCallback? onZoom;

  @override
  State<ModernTouchpadView> createState() => _ModernTouchpadViewState();
}

class _ModernTouchpadViewState extends State<ModernTouchpadView> {
  final Set<int> _activePointers = {};
  Offset? _lastSinglePos;
  Offset? _lastCentroid;
  Offset _lastVelocity = Offset.zero;
  Timer? _inertiaTimer;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _didMove = false;
  bool _multiTouch = false;
  bool _isTouching = false;

  void _cancelInertia() {
    _inertiaTimer?.cancel();
    _inertiaTimer = null;
  }

  void _startInertia(Offset velocity) {
    _cancelInertia();
    var vx = velocity.dx * 0.014;
    var vy = velocity.dy * 0.014;
    if (vx.abs() < 0.8 && vy.abs() < 0.8) return;

    var step = 0;
    _inertiaTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      step++;
      final factor = 1.0 - (step / 10.0);
      if (factor <= 0 || step >= 10) {
        timer.cancel();
        widget.onPanEnd();
        return;
      }
      final ease = factor * factor;
      if (_multiTouch) {
        widget.onScroll(vx * ease, vy * ease);
      } else {
        widget.onPan(vx * ease, vy * ease);
      }
    });
  }

  @override
  void dispose() {
    _cancelInertia();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showBrowserBar =
        widget.onBack != null ||
        widget.onForward != null ||
        widget.onReload != null ||
        widget.onHome != null ||
        widget.onZoom != null;

    return Column(
      children: [
        Expanded(
          child: Listener(
            onPointerDown: (e) {
              _cancelInertia();
              _activePointers.add(e.pointer);
              setState(() => _isTouching = true);
              if (_activePointers.length == 1) {
                _lastSinglePos = e.localPosition;
                _didMove = false;
                _multiTouch = false;
                _lastVelocity = Offset.zero;
              } else {
                _multiTouch = true;
                _lastCentroid = e.localPosition;
              }
            },
            onPointerMove: (e) {
              if (_activePointers.length >= 2) {
                final prev = _lastCentroid ?? e.localPosition;
                final delta = e.localPosition - prev;
                _lastCentroid = e.localPosition;
                if (delta.distance > 0.5) {
                  _didMove = true;
                  widget.onScroll(delta.dx, delta.dy);
                }
              } else {
                final prev = _lastSinglePos ?? e.localPosition;
                final delta = e.localPosition - prev;
                _lastSinglePos = e.localPosition;
                if (delta.distance > 0.5) {
                  _didMove = true;
                  _lastVelocity = delta * 60;
                  widget.onPan(delta.dx, delta.dy);
                }
              }
            },
            onPointerUp: (e) {
              _activePointers.remove(e.pointer);
              if (_activePointers.isEmpty) {
                setState(() => _isTouching = false);
                if (!_didMove) {
                  if (_multiTouch) {
                    widget.onTap(3);
                  } else {
                    final now = DateTime.now();
                    if (now.difference(_lastTapAt).inMilliseconds < 280) {
                      widget.onTap(2);
                    } else {
                      widget.onTap(1);
                    }
                    _lastTapAt = now;
                  }
                  widget.onPanEnd();
                } else {
                  _startInertia(_lastVelocity);
                }
                _lastSinglePos = null;
                _lastCentroid = null;
              }
            },
            onPointerCancel: (e) {
              _activePointers.remove(e.pointer);
              if (_activePointers.isEmpty) {
                setState(() => _isTouching = false);
                widget.onPanEnd();
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: double.infinity,
              decoration: BoxDecoration(
                color: _isTouching
                    ? const Color(0xFF282930)
                    : const Color(0xFF232429),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: widget.isSystemMode
                      ? DuoPalette.brandBlue.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.isSystemMode
                              ? Icons.swipe_rounded
                              : Icons.near_me_rounded,
                          size: 38,
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.hintText ??
                              (widget.isSystemMode
                                  ? context.l10n.touchpadSystemHint
                                  : context.l10n.touchpadCursorHint),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.42),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onToggleSystemMode != null ||
                      widget.onToggleFullScreen != null)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Row(
                        children: [
                          if (widget.onToggleSystemMode != null)
                            GestureDetector(
                              onTap: widget.onToggleSystemMode,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: widget.isSystemMode
                                            ? DuoPalette.brandBlue
                                            : DuoPalette.readyGreen,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      widget.isSystemMode
                                          ? context.l10n.touchpadModeSystem
                                          : context.l10n.touchpadModeCursor,
                                      style: const TextStyle(
                                        color: DuoPalette.textPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (widget.onToggleFullScreen != null) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: widget.onToggleFullScreen,
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  widget.isFullScreen
                                      ? Icons.fullscreen_exit_rounded
                                      : Icons.fullscreen_rounded,
                                  color: Colors.white.withValues(alpha: 0.8),
                                  size: 17,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (showBrowserBar)
          // 1:1 复刻底部 5 键浏览器导航条：后退 / 前进 / 刷新 / 主页 / 放大
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1B21),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 0.9,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(
                  CupertinoIcons.chevron_back,
                  context.l10n.touchpadNavBack,
                  widget.onBack ?? () {},
                ),
                _navItem(
                  CupertinoIcons.chevron_forward,
                  context.l10n.touchpadNavForward,
                  widget.onForward ?? () {},
                ),
                _navItem(
                  CupertinoIcons.refresh,
                  context.l10n.touchpadNavReload,
                  widget.onReload ?? () {},
                ),
                _navItem(
                  CupertinoIcons.house_fill,
                  context.l10n.touchpadNavHome,
                  widget.onHome ?? () {},
                ),
                _navItem(
                  CupertinoIcons.zoom_in,
                  context.l10n.touchpadNavZoom,
                  widget.onZoom ?? () {},
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: _clickBarButton(
                  context.l10n.touchpadLeftClick,
                  () => widget.onTap(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _clickBarButton(
                  context.l10n.touchpadRightBack,
                  () => widget.onTap(3),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _navItem(IconData icon, String label, VoidCallback onTap) {
    return TactilePressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clickBarButton(String label, VoidCallback onTap) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2028),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.9,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: DuoPalette.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
