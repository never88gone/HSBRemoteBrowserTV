import 'package:flutter/material.dart';

/// 100% 对齐 iOS 端 DuoDesignSystem.swift 的视觉色板与几何度量
class DuoTheme {
  DuoTheme._();

  static const Color canvasBg = Color(0xFF0D0E12); // rgb(13, 14, 18)
  static const Color cardFill = Color(0xF01E1F28); // rgb(30, 31, 40) @ 94%
  static const Color cardElevated = Color(0xF5282A33); // rgb(40, 42, 51) @ 96%
  static const Color stroke = Color(0x16FFFFFF);
  static const Color strokeBright = Color(0x29FFFFFF);

  static const Color accentRed = Color(0xFFFF453A);
  static const Color hawthornRed = Color(0xFFE02438);
  static const Color brandBlue = Color(0xFF268CFF);
  static const Color readyGreen = Color(0xFF34C759);
  static const Color warmOrange = Color(0xFFFF9500);
  static const Color brightYellow = Color(0xFFFFD60A);

  static const Color textPrimary = Color(0xFFF5F7FC);
  static const Color textSecondary = Color(0xFFA1A6B5);
  static const Color textMuted = Color(0xFF707585);

  static const double cardRadius = 22.0;
  static const double innerCardRadius = 16.0;
  static const double compactCardRadius = 14.0;

  static ThemeData buildThemeData() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: canvasBg,
      colorScheme: const ColorScheme.dark(
        primary: accentRed,
        secondary: brandBlue,
        surface: cardFill,
        error: accentRed,
      ),
      fontFamilyFallback: const [
        'PingFang SC',
        'SF Pro Rounded',
        'Microsoft YaHei UI',
        'Segoe UI',
      ],
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accentRed;
          return cardElevated;
        }),
      ),
      useMaterial3: true,
    );
  }
}

class DuoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double cornerRadius;
  final Color? fill;
  final Color? borderColor;

  const DuoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.cornerRadius = DuoTheme.cardRadius,
    this.fill,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill ?? DuoTheme.cardFill,
        borderRadius: BorderRadius.circular(cornerRadius),
        border: Border.all(color: borderColor ?? DuoTheme.stroke, width: 1),
      ),
      child: child,
    );
  }
}
