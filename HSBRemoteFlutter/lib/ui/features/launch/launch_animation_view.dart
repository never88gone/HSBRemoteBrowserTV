import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_locale.dart';
import '../../core/duo_theme.dart';

class LaunchAnimationView extends StatefulWidget {
  const LaunchAnimationView({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<LaunchAnimationView> createState() => _LaunchAnimationViewState();
}

class _LaunchAnimationViewState extends State<LaunchAnimationView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _opacity;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
    _finishTimer = Timer(const Duration(milliseconds: 900), widget.onFinished);
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: DuoPalette.canvasBg,
      child: Center(
        child: FadeTransition(
          opacity: _opacity,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.85, end: 1.0).animate(_scale),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/images/applogo.png',
                    width: 96,
                    height: 96,
                    errorBuilder: (_, _, _) => Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: DuoPalette.hawthornRed,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.settings_remote_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  context.l10n.appTitle,
                  style: const TextStyle(
                    color: DuoPalette.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.launchTagline,
                  style: const TextStyle(
                    color: DuoPalette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
