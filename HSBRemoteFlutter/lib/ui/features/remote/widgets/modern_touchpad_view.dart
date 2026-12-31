import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/app_locale.dart';
import '../../../core/duo_theme.dart';

class TouchpadQuickKey {
  const TouchpadQuickKey({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// 1:1 复刻原生 `ModernTouchpadView.swift` 并增强多指质心滚动与长按左键拖拽
class ModernTouchpadView extends StatefulWidget {
  const ModernTouchpadView({
    super.key,
    required this.onPan,
    required this.onPanEnd,
    required this.onTap,
    required this.onScroll,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onMiddleClick,
    this.onKeyboard,
    this.topActions,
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
  final VoidCallback? onDragStart;
  final void Function(double dx, double dy)? onDragUpdate;
  final VoidCallback? onDragEnd;
  final VoidCallback? onMiddleClick;
  final VoidCallback? onKeyboard;
  final List<TouchpadQuickKey>? topActions;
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
  final Map<int, Offset> _pointerPositions = {};
  Offset? _lastCentroid;
  Offset _lastVelocity = Offset.zero;
  Timer? _inertiaTimer;
  Timer? _longPressTimer;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _didMove = false;
  bool _multiTouch = false;
  bool _isTouching = false;
  bool _isDragging = false;

  void _cancelTimers() {
    _inertiaTimer?.cancel();
    _inertiaTimer = null;
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void _cancelInertia() {
    _inertiaTimer?.cancel();
    _inertiaTimer = null;
  }

  Offset _computeCentroid() {
    if (_pointerPositions.isEmpty) return Offset.zero;
    var sum = Offset.zero;
    for (final p in _pointerPositions.values) {
      sum += p;
    }
    return sum / _pointerPositions.length.toDouble();
  }

  void _startInertia(Offset velocity) {
    _cancelInertia();
    if (_isDragging) return;
    var vx = velocity.dx * 0.014;
    var vy = velocity.dy * 0.014;
    if (vx.abs() < 0.8 && vy.abs() < 0.8) return;

    var step = 0;
    final wasMulti = _multiTouch;
    _inertiaTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      step++;
      final factor = 1.0 - (step / 10.0);
      if (factor <= 0 || step >= 10) {
        timer.cancel();
        widget.onPanEnd();
        return;
      }
      final ease = factor * factor;
      if (wasMulti) {
        widget.onScroll(vx * ease, vy * ease);
      } else {
        widget.onPan(vx * ease, vy * ease);
      }
    });
  }

  @override
  void dispose() {
    _cancelTimers();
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
    final hasDesktopTopActions =
        widget.topActions != null && widget.topActions!.isNotEmpty;

    return Column(
      children: [
        if (hasDesktopTopActions) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in widget.topActions!) ...[
                  TactilePressable(
                    onTap: item.onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F2028),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 13, color: Colors.white70),
                          const SizedBox(width: 5),
                          Text(
                            item.label,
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
                  const SizedBox(width: 7),
                ],
                if (widget.onToggleFullScreen != null)
                  TactilePressable(
                    onTap: widget.onToggleFullScreen!,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: widget.isFullScreen
                            ? DuoPalette.accentRed.withValues(alpha: 0.25)
                            : const Color(0xFF1F2028),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: widget.isFullScreen
                              ? DuoPalette.accentRed.withValues(alpha: 0.6)
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Icon(
                        widget.isFullScreen
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: Listener(
            onPointerDown: (e) {
              _cancelTimers();
              _pointerPositions[e.pointer] = e.localPosition;
              setState(() => _isTouching = true);
              _lastCentroid = _computeCentroid();
              if (_pointerPositions.length == 1) {
                _didMove = false;
                _multiTouch = false;
                _isDragging = false;
                _lastVelocity = Offset.zero;
                if (widget.onDragStart != null) {
                  _longPressTimer = Timer(
                    const Duration(milliseconds: 320),
                    () {
                      if (!mounted ||
                          _pointerPositions.length != 1 ||
                          _didMove) {
                        return;
                      }
                      HapticFeedback.mediumImpact();
                      setState(() => _isDragging = true);
                      widget.onDragStart!.call();
                    },
                  );
                }
              } else {
                _multiTouch = true;
                if (_isDragging) {
                  setState(() => _isDragging = false);
                  widget.onDragEnd?.call();
                }
              }
            },
            onPointerMove: (e) {
              if (!_pointerPositions.containsKey(e.pointer)) return;
              _pointerPositions[e.pointer] = e.localPosition;
              final nextCentroid = _computeCentroid();
              final prev = _lastCentroid ?? nextCentroid;
              final delta = nextCentroid - prev;
              _lastCentroid = nextCentroid;

              if (delta.distance <= 0.4) return;
              _didMove = true;
              _longPressTimer?.cancel();

              if (_isDragging) {
                widget.onDragUpdate?.call(delta.dx, delta.dy);
              } else if (_pointerPositions.length >= 2) {
                _lastVelocity = delta * 50;
                widget.onScroll(delta.dx, delta.dy);
              } else {
                _lastVelocity = delta * 60;
                widget.onPan(delta.dx, delta.dy);
              }
            },
            onPointerUp: (e) {
              _pointerPositions.remove(e.pointer);
              if (_pointerPositions.isNotEmpty) {
                // 当从双指松开一根手指时重置质心避免瞬跳
                _lastCentroid = _computeCentroid();
                return;
              }
              _longPressTimer?.cancel();
              final wasDragging = _isDragging;
              setState(() {
                _isTouching = false;
                _isDragging = false;
              });
              if (wasDragging) {
                widget.onDragEnd?.call();
                widget.onPanEnd();
              } else if (!_didMove) {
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
              _lastCentroid = null;
            },
            onPointerCancel: (e) {
              _pointerPositions.remove(e.pointer);
              if (_pointerPositions.isNotEmpty) {
                _lastCentroid = _computeCentroid();
                return;
              }
              _cancelTimers();
              final wasDragging = _isDragging;
              setState(() {
                _isTouching = false;
                _isDragging = false;
              });
              if (wasDragging) {
                widget.onDragEnd?.call();
              }
              widget.onPanEnd();
              _lastCentroid = null;
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: double.infinity,
              decoration: BoxDecoration(
                color: _isDragging
                    ? const Color(0xFF322327)
                    : (_isTouching
                        ? const Color(0xFF282930)
                        : const Color(0xFF232429)),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _isDragging
                      ? DuoPalette.accentRed.withValues(alpha: 0.75)
                      : (widget.isSystemMode
                          ? DuoPalette.brandBlue.withValues(alpha: 0.45)
                          : Colors.white.withValues(alpha: 0.08)),
                  width: _isDragging ? 1.5 : 1.0,
                ),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isDragging
                              ? Icons.drag_indicator_rounded
                              : (widget.isSystemMode
                                  ? Icons.swipe_rounded
                                  : Icons.near_me_rounded),
                          size: 38,
                          color: _isDragging
                              ? DuoPalette.accentRed.withValues(alpha: 0.85)
                              : Colors.white.withValues(alpha: 0.28),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isDragging
                              ? context.l10n.touchpadDraggingHint
                              : (widget.hintText ??
                                  (widget.isSystemMode
                                      ? context.l10n.touchpadSystemHint
                                      : context.l10n.touchpadCursorHint)),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _isDragging
                                ? Colors.white.withValues(alpha: 0.88)
                                : Colors.white.withValues(alpha: 0.42),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!hasDesktopTopActions &&
                      (widget.onToggleSystemMode != null ||
                          widget.onToggleFullScreen != null))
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
              if (widget.onMiddleClick != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _clickBarButton(
                    context.l10n.touchpadMiddleClick,
                    widget.onMiddleClick!,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: _clickBarButton(
                  context.l10n.touchpadRightBack,
                  () => widget.onTap(3),
                ),
              ),
              if (widget.onKeyboard != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TactilePressable(
                    onTap: widget.onKeyboard!,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: DuoPalette.hawthornRed,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          context.l10n.touchpadKeyboard,
                          style: const TextStyle(
                            color: Colors.white,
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
