import 'package:flutter/material.dart';

import 'state/host_controller.dart';
import 'theme/duo_theme.dart';
import 'ui/desktop_host_home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = HostController();
  controller.initialize();
  runApp(TanghuluDesktopApp(controller: controller));
}

class TanghuluDesktopApp extends StatelessWidget {
  final HostController controller;

  const TanghuluDesktopApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '糖葫芦遥控器',
      debugShowCheckedModeBanner: false,
      theme: DuoTheme.buildThemeData(),
      home: DesktopHostHomePage(controller: controller),
    );
  }
}
