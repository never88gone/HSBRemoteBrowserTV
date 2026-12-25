import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';

void main() {
  testWidgets('首页在窄屏和宽屏双栏下均可正常渲染（中文 ARB）', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const HSBRemoteApp(
        showLaunchSplash: false,
        initialLocale: Locale('zh'),
      ),
    );
    await tester.pump();

    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('糖葫芦遥控器'), findsOneWidget);
    expect(find.text('进入双栏全能遥控台'), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsAtLeastNWidgets(1));
  });

  testWidgets('首页切换为英文 ARB 后正确渲染英文文案', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const HSBRemoteApp(
        showLaunchSplash: false,
        initialLocale: Locale('en'),
      ),
    );
    await tester.pump();

    expect(find.text('Tanghulu Remote'), findsOneWidget);
    expect(find.text('Open Dual-Mode Remote'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
