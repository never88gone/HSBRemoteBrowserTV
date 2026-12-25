import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/remote_constants.dart';

/// 1:1 复刻原生 `ModernDPadView.swift` 现代极简同心圆 D-Pad 轮盘
class ModernDPadView extends StatefulWidget {
  const ModernDPadView({
    super.key,
    required this.onDirection,
    required this.onSelect,
    this.onLongPressSelect,
    this.size = 246,
  });

  final void Function(DPadDirection direction) onDirection;
  final VoidCallback onSelect;
  final VoidCallback? onLongPressSelect;
  final double size;

  @override
  State<ModernDPadView> createState() => _ModernDPadViewState();
}

class _ModernDPadViewState extends State<ModernDPadView> {
  DPadDirection? _pressedDir;
  bool _isCenterPressed = false;
  Timer? _blinkTimer;

  void _flashDir(DPadDirection dir) {
    _blinkTimer?.cancel();
    setState(() => _pressedDir = dir);
    _blinkTimer = Timer(const Duration(milliseconds: 190), () {
      if (mounted) setState(() => _pressedDir = null);
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    super.dispose();
  }

  Alignment _highlightAlignment(DPadDirection d) => switch (d) {
    DPadDirection.up => Alignment.topCenter,
    DPadDirection.down => Alignment.bottomCenter,
    DPadDirection.left => Alignment.centerLeft,
    DPadDirection.right => Alignment.centerRight,
  };

  @override
  Widget build(BuildContext context) {
    final outer = widget.size;
    final center = outer * 0.36;
    final offsetDist = outer * 0.35;

    return SizedBox(
      width: outer,
      height: outer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 外盘圆环底座（径向微渐变 + 1.5px 白色 0.12 细描边）
          Container(
            width: outer,
            height: outer,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment.center,
                radius: 0.55,
                colors: [Color(0xFF21222A), Color(0xFF1A1B22)],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
          ),

          // 四向按压白色径向高光光晕
          if (_pressedDir != null)
            IgnorePointer(
              child: Container(
                width: outer,
                height: outer,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: _highlightAlignment(_pressedDir!),
                    radius: 0.65,
                    colors: [
                      Colors.white.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

          // 上
          Transform.translate(
            offset: Offset(0, -offsetDist),
            child: _dirButton(DPadDirection.up, CupertinoIcons.chevron_up),
          ),
          // 下
          Transform.translate(
            offset: Offset(0, offsetDist),
            child: _dirButton(DPadDirection.down, CupertinoIcons.chevron_down),
          ),
          // 左
          Transform.translate(
            offset: Offset(-offsetDist, 0),
            child: _dirButton(DPadDirection.left, CupertinoIcons.chevron_left),
          ),
          // 右
          Transform.translate(
            offset: Offset(offsetDist, 0),
            child: _dirButton(
              DPadDirection.right,
              CupertinoIcons.chevron_right,
            ),
          ),

          // 中央 OK 确认键
          GestureDetector(
            onTapDown: (_) => setState(() => _isCenterPressed = true),
            onTapUp: (_) {
              setState(() => _isCenterPressed = false);
              widget.onSelect();
            },
            onTapCancel: () => setState(() => _isCenterPressed = false),
            onLongPress: () {
              setState(() => _isCenterPressed = false);
              widget.onLongPressSelect?.call();
            },
            child: AnimatedScale(
              scale: _isCenterPressed ? 0.94 : 1.0,
              duration: const Duration(milliseconds: 110),
              child: Container(
                width: center,
                height: center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _isCenterPressed
                        ? const [Color(0xFF3E404C), Color(0xFF2B2D36)]
                        : const [Color(0xFF2D2E37), Color(0xFF21222A)],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'OK',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dirButton(DPadDirection dir, IconData icon) {
    final active = _pressedDir == dir;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _flashDir(dir),
      onTap: () {
        _flashDir(dir);
        widget.onDirection(dir);
      },
      child: SizedBox(
        width: 58,
        height: 58,
        child: Center(
          child: AnimatedScale(
            scale: active ? 1.25 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: Icon(
              icon,
              size: 16,
              color: active
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.52),
            ),
          ),
        ),
      ),
    );
  }
}
