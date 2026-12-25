import 'package:flutter/material.dart';

import '../ui/features/home/home_page.dart';
import '../ui/features/home/watch_and_hardware_page.dart';
import '../ui/features/llm/ai_chat_page.dart';
import '../ui/features/llm/ai_model_center_page.dart';
import '../ui/features/remote/remote_container_page.dart';
import '../ui/features/scanner/qr_scanner_page.dart';
import '../ui/features/settings/settings_page.dart';

abstract final class AppRoutes {
  static const String home = '/';
  static const String remote = '/remote';
  static const String scanner = '/scanner';
  static const String watchAndHardware = '/watch_hardware';
  static const String settings = '/settings';
  static const String aiModelCenter = '/ai_model_center';
  static const String llmTest = '/llm_test';
  static const String aiAvatarChat = '/ai_avatar_chat';

  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    final page = switch (routeSettings.name) {
      remote => const RemoteContainerPage(),
      scanner => const QrScannerPage(),
      watchAndHardware => const WatchAndHardwarePage(),
      settings => const SettingsPage(),
      aiModelCenter => const AIModelCenterPage(),
      llmTest => const AIChatPage(isAvatarMode: false),
      aiAvatarChat => const AIChatPage(isAvatarMode: true),
      _ => const HomePage(),
    };
    return MaterialPageRoute<void>(settings: routeSettings, builder: (_) => page);
  }
}
