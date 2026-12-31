import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';
import 'package:hsb_remote_flutter/app/app_locale.dart';
import 'package:hsb_remote_flutter/l10n/app_localizations.dart';
import 'package:hsb_remote_flutter/ui/core/duo_theme.dart';
import 'package:hsb_remote_flutter/ui/features/launch/launch_animation_view.dart';
import 'package:hsb_remote_flutter/ui/features/remote/widgets/modern_touchpad_view.dart';
import 'package:hsb_remote_flutter/ui/features/settings/about_page.dart';
import 'package:hsb_remote_flutter/ui/features/settings/contact_us_page.dart';
import 'package:hsb_remote_flutter/ui/features/settings/open_source_libraries_page.dart';
import 'package:hsb_remote_flutter/ui/features/settings/privacy_policy_page.dart';
import 'package:hsb_remote_flutter/ui/features/settings/settings_page.dart';
import 'package:provider/provider.dart';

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

  testWidgets('启动动画完整播放后回调 onFinished', (tester) async {
    var autoFinished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LaunchAnimationView(
          onFinished: () => autoFinished = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 550));
    expect(autoFinished, isFalse);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(autoFinished, isFalse);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(autoFinished, isTrue);
  });

  testWidgets('启动动画支持点击提前跳过', (tester) async {
    var tapFinished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LaunchAnimationView(
          onFinished: () => tapFinished = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(LaunchAnimationView));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapFinished, isTrue);
  });

  testWidgets('设置页及联系我们/关于/隐私/开源组件页面正常渲染', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget wrap(Widget child) => ChangeNotifierProvider(
      create: (_) => AppLocaleController(initialLocale: const Locale('zh')),
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildDuoDarkTheme(),
        home: child,
      ),
    );

    await tester.pumpWidget(wrap(const SettingsPage()));
    await tester.pump();
    expect(find.text('联系我们'), findsOneWidget);
    expect(find.text('关于我们'), findsOneWidget);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('第三方开源组件'), findsOneWidget);

    await tester.pumpWidget(wrap(const ContactUsPage()));
    await tester.pump();
    expect(find.text('https://www.thltv.com/'), findsOneWidget);
    expect(find.text('https://t.me/tanghulutvos'), findsOneWidget);
    expect(find.text('support@thltv.com'), findsOneWidget);
    expect(find.text('github.com/never88gone/HSBRemoteBrowserTV'), findsOneWidget);

    await tester.pumpWidget(wrap(const AboutPage()));
    await tester.pump();
    expect(find.text('Copyright © 2026 THL. All rights reserved.'), findsAtLeastNWidgets(1));

    await tester.pumpWidget(wrap(const PrivacyPolicyPage()));
    await tester.pump();
    expect(find.text('1. 数据收集与使用'), findsOneWidget);

    await tester.pumpWidget(wrap(const OpenSourceLibrariesPage()));
    await tester.pump();
    expect(find.text('Flutter SDK'), findsOneWidget);
    expect(find.text('BouncyCastle'), findsOneWidget);
  });

  testWidgets('桌面触控板单指移动、双指质心滚动、双击、双指右击与长按拖拽逻辑精确响应', (tester) async {
    final panEvents = <Offset>[];
    final scrollEvents = <Offset>[];
    final taps = <int>[];
    var dragStarts = 0;
    final dragUpdates = <Offset>[];
    var dragEnds = 0;
    var middleClicks = 0;
    var escClicks = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildDuoDarkTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 380,
            height: 600,
            child: ModernTouchpadView(
              topActions: [
                TouchpadQuickKey(
                  icon: CupertinoIcons.escape,
                  label: 'Esc',
                  onTap: () => escClicks++,
                ),
              ],
              onPan: (dx, dy) => panEvents.add(Offset(dx, dy)),
              onPanEnd: () {},
              onTap: taps.add,
              onScroll: (dx, dy) => scrollEvents.add(Offset(dx, dy)),
              onDragStart: () => dragStarts++,
              onDragUpdate: (dx, dy) => dragUpdates.add(Offset(dx, dy)),
              onDragEnd: () => dragEnds++,
              onMiddleClick: () => middleClicks++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. 顶部快捷键与底部中键触发
    await tester.tap(find.text('Esc'));
    await tester.tap(find.text('中键'));
    await tester.pump();
    expect(escClicks, 1);
    expect(middleClicks, 1);

    final padCenter = tester.getCenter(find.byType(AnimatedContainer).first);

    // 2. 单指滑动测试
    final g1 = await tester.startGesture(padCenter);
    await g1.moveBy(const Offset(24, 12));
    await g1.moveBy(const Offset(16, 8));
    await g1.up();
    await tester.pump();
    expect(panEvents.length, greaterThanOrEqualTo(2));
    final totalPanX = panEvents.fold<double>(0, (s, o) => s + o.dx);
    expect(totalPanX, closeTo(40.0, 2.0));

    // 3. 双指平行向下滚动测试（验证质心平均值不会因为两指相距 80px 而发生偏移跳变）
    scrollEvents.clear();
    final f1 = await tester.startGesture(padCenter + const Offset(-40, 0), pointer: 10);
    final f2 = await tester.startGesture(padCenter + const Offset(40, 0), pointer: 11);
    await f1.moveBy(const Offset(0, 20));
    await f2.moveBy(const Offset(0, 20));
    await f1.up();
    await f2.up();
    await tester.pump();
    expect(scrollEvents.length, 2);
    // 两指分别移动 (0, 20)，每次质心均平滑移动 (0, 10)，无跳变负值或水平偏移
    for (final ev in scrollEvents) {
      expect(ev.dx.abs(), lessThan(0.01));
      expect(ev.dy, closeTo(10.0, 0.01));
    }

    // 4. 双指轻点触发右键 (mode=3)
    taps.clear();
    final t1 = await tester.startGesture(padCenter + const Offset(-30, 0), pointer: 20);
    final t2 = await tester.startGesture(padCenter + const Offset(30, 0), pointer: 21);
    await t1.up();
    await t2.up();
    await tester.pump();
    expect(taps, [3]);

    // 5. 长按 350ms 后拖拽发送 began / changed / ended
    final d = await tester.startGesture(padCenter, pointer: 30);
    await tester.pump(const Duration(milliseconds: 350));
    expect(dragStarts, 1);
    await d.moveBy(const Offset(18, -10));
    await d.up();
    await tester.pump();
    expect(dragUpdates.length, 1);
    expect(dragUpdates.first.dx, closeTo(18.0, 0.1));
    expect(dragUpdates.first.dy, closeTo(-10.0, 0.1));
    expect(dragEnds, 1);
  });

  testWidgets('英文模式下设置、联系我们与触控板完整渲染英文文案', (tester) async {
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget wrapEn(Widget child) => ChangeNotifierProvider(
      create: (_) => AppLocaleController(initialLocale: const Locale('en')),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildDuoDarkTheme(),
        home: child,
      ),
    );

    await tester.pumpWidget(wrapEn(const SettingsPage()));
    await tester.pump();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('App Language'), findsOneWidget);
    expect(find.text('Contact Us'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('About Us'), findsOneWidget);

    await tester.pumpWidget(wrapEn(const ContactUsPage()));
    await tester.pump();
    expect(find.text('Official Support & Community'), findsOneWidget);
    expect(find.text('Official Website'), findsOneWidget);
    expect(find.text('Telegram Group'), findsOneWidget);
    expect(find.text('Support Email'), findsOneWidget);
    expect(find.text('GitHub Repository'), findsOneWidget);

    await tester.pumpWidget(
      wrapEn(
        Scaffold(
          body: SizedBox(
            width: 380,
            height: 600,
            child: ModernTouchpadView(
              onPan: (_, _) {},
              onPanEnd: () {},
              onTap: (_) {},
              onScroll: (_, _) {},
              onMiddleClick: () {},
              onKeyboard: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Middle'), findsOneWidget);
    expect(find.text('Keyboard'), findsOneWidget);
  });
}
