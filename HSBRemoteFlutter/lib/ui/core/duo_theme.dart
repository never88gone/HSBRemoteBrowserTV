import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// 严格对齐原 iOS `DuoDesignSystem.swift` 的空间度量
abstract final class DuoMetrics {
  static const double wideBreakpoint = 550;
  static const double outerPadding = 20;
  static const double trailingPadding = 22;
  static const double columnGap = 26;
  static const double sidebarReserveWidth = 92;
  static const double sidebarHeight = 252;

  static const double cardRadius = 22;
  static const double innerCardRadius = 16;
  static const double compactCardRadius = 14;

  static double columnWidth(double totalWidth) {
    final w = (totalWidth - outerPadding - trailingPadding - columnGap) / 2.0;
    return w < 220 ? 220 : w;
  }

  static double lowerRightReducedWidth(double totalWidth) {
    final fullRightWidth = columnWidth(totalWidth);
    final w = fullRightWidth - (sidebarReserveWidth - trailingPadding);
    return w < 160 ? 160 : w;
  }
}

/// 严格对齐原 iOS `DuoPalette` 与原生深色极简硬件遥控配色
abstract final class DuoPalette {
  static const Color canvasBg = Color(0xFF0D0E12);
  static const Color canvasBgTop = Color(0xFF14161D);
  static const Color cardFill = Color(0xFF1C1D24);
  static const Color cardElevated = Color(0xFF252730);
  static const Color segmentTrack = Color(0xFF262832);
  static const Color segmentThumb = Color(0xFF636670);
  static const Color stroke = Color(0x14FFFFFF);
  static const Color strokeBright = Color(0x24FFFFFF);

  static const Color accentRed = Color(0xFFFF453A);
  static const Color hawthornRed = Color(0xFFE02438);
  static const Color brandBlue = Color(0xFF268CFF);
  static const Color brandPurple = Color(0xFFA855F7);
  static const Color readyGreen = Color(0xFF34C759);
  static const Color warmOrange = Color(0xFFFF9500);
  static const Color brightYellow = Color(0xFFFFD60A);

  static const Color textPrimary = Color(0xFFF5F7FC);
  static const Color textSecondary = Color(0xFFA1A6B5);
  static const Color textMuted = Color(0xFF707585);
  static const Color silverInactive = Color(0xFFA1A6B8);
}

/// 原生微渐变暗夜背景（对应 `Color.auroraBackgroundGradient`）
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF121319),
            Color(0xFF0E0F14),
            Color(0xFF0B0C10),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// 统一深色 Theme（极简克制，去 Material 默认蓝色高亮）
ThemeData buildDuoDarkTheme() {
  const colorScheme = ColorScheme.dark(
    primary: DuoPalette.brandBlue,
    secondary: DuoPalette.hawthornRed,
    surface: DuoPalette.cardFill,
    error: DuoPalette.accentRed,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onSurface: DuoPalette.textPrimary,
    onError: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: DuoPalette.canvasBg,
    canvasColor: DuoPalette.canvasBg,
    splashColor: Colors.white.withValues(alpha: 0.05),
    highlightColor: Colors.white.withValues(alpha: 0.04),
    appBarTheme: const AppBarTheme(
      backgroundColor: DuoPalette.canvasBg,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        color: DuoPalette.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: DuoPalette.stroke,
      thickness: 0.6,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: DuoPalette.cardElevated,
      contentTextStyle: const TextStyle(color: DuoPalette.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF1C1D25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(
        color: DuoPalette.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: DuoPalette.textSecondary,
        fontSize: 14,
      ),
    ),
  );
}

/// 统一深炭黑圆角卡片组件（克制细描边）
class DuoCard extends StatelessWidget {
  const DuoCard({
    super.key,
    required this.child,
    this.padding,
    this.cornerRadius = DuoMetrics.cardRadius,
    this.fill = DuoPalette.cardFill,
    this.stroke = DuoPalette.stroke,
    this.lineWidth = 0.9,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double cornerRadius;
  final Color fill;
  final Color stroke;
  final double lineWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(cornerRadius),
      border: Border.all(color: stroke, width: lineWidth),
    );
    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (onTap == null) {
      return Container(decoration: decoration, child: content);
    }

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          borderRadius: BorderRadius.circular(cornerRadius),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

/// 1:1 复刻 iOS 原生 `SegmentedPickerStyle` 灰底滑块分段切换器
class IosSegmentedControl<T> extends StatelessWidget {
  const IosSegmentedControl({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.height = 36,
  });

  final List<(T value, String label)> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final selectedIndex = items.indexWhere((e) => e.$1 == selectedValue);
    return Container(
      height: height,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: DuoPalette.segmentTrack,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05), width: 0.6),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: (selectedIndex < 0 ? 0 : selectedIndex) * segWidth,
                top: 0,
                bottom: 0,
                width: segWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: DuoPalette.segmentThumb,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: items.map((item) {
                  final active = item.$1 == selectedValue;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(item.$1),
                      child: Center(
                        child: Text(
                          item.$2,
                          maxLines: 1,
                          style: TextStyle(
                            color: active
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.72),
                            fontSize: 13.5,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w500,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 统一原生极简状态胶囊（无厚重背景框，轻盈点缀）
class DuoStatusBadge extends StatelessWidget {
  const DuoStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.showDot = false,
    this.activeText = false,
    this.fontSize = 11.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool showDot;
  final bool activeText;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: DuoPalette.cardElevated.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6.5,
              height: 6.5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5.5),
          ] else if (icon != null) ...[
            Icon(icon, size: 12.5, color: color),
            const SizedBox(width: 4.5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: activeText
                    ? DuoPalette.textPrimary
                    : DuoPalette.textSecondary,
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 统一轻按缩放回弹交互容器（模拟 SwiftUI PlainButtonStyle + scaleEffect）
class TactilePressable extends StatefulWidget {
  const TactilePressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// 提供给全局子页面的 Cupertino 风格返回按钮
Widget buildBackButton(BuildContext context) {
  return IconButton(
    icon: const Icon(CupertinoIcons.back, size: 22, color: Colors.white),
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// 1:1 复刻原生截图中的 38x38 深灰圆形玻璃返回按钮
class IosCircleBackButton extends StatelessWidget {
  const IosCircleBackButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePressable(
      onTap: onTap ?? () => Navigator.of(context).maybePop(),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF282A33).withValues(alpha: 0.92),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
            width: 0.9,
          ),
        ),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.only(right: 2),
            child: Icon(
              CupertinoIcons.back,
              size: 19,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// 1:1 复刻原生子页面顶栏（圆形返回 + 标题 + 右侧操作槽）
class IosSubpageHeader extends StatelessWidget {
  const IosSubpageHeader({
    super.key,
    required this.title,
    this.trailing,
    this.centerTitle = true,
    this.onBack,
  });

  final String title;
  final Widget? trailing;
  final bool centerTitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: [
          IosCircleBackButton(onTap: onBack),
          if (centerTitle) ...[
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            if (trailing != null) trailing! else const SizedBox(width: 38),
          ] else ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            ?trailing,
          ],
        ],
      ),
    );
  }
}
