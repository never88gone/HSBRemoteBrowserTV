import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';
import 'package:hsb_remote_flutter/data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import 'package:hsb_remote_flutter/domain/models/remote_constants.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

const String _pairHost = String.fromEnvironment('PAIR_HOST', defaultValue: '127.0.0.1');
const String _pairPort = String.fromEnvironment('PAIR_PORT', defaultValue: '56789');
const String _pairToken = String.fromEnvironment('PAIR_TOKEN');

Future<void> _settle(WidgetTester tester, {int ms = 1000}) async {
  final steps = (ms / 100).ceil();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _snapTv(String name) async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(
      Uri.parse('http://127.0.0.1:49876/snap?name=$name'),
    );
    final res = await req.close();
    await res.drain<void>();
  } catch (e) {
    debugPrint('[E2E_TVOS] _snapTv($name) failed: $e');
  } finally {
    client.close();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('使用 Flutter 遥控器逐帧实机控制 tvOS 糖葫芦浏览器', (tester) async {
    await tester.pumpWidget(
      const HSBRemoteApp(
        showLaunchSplash: false,
        initialLocale: Locale('zh'),
      ),
    );
    await _settle(tester, ms: 1200);
    await binding.convertFlutterSurfaceToImage();
    await _settle(tester, ms: 300);

    final ctx = tester.element(find.byType(Scaffold).first);
    final coordinator = Provider.of<DualModeRemoteCoordinator>(ctx, listen: false);

    // 1. 免扫码恢复已配对 TLS 1.2 PSK 长连接（无凭据时回退到 PAIR_TOKEN）
    bool initiated = await coordinator.screenClient.restoreSavedConnectionIfAvailable();
    for (var i = 0; i < 20 && initiated; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      if (coordinator.isBrowserConnected) break;
    }
    if (!coordinator.isBrowserConnected && _pairToken.isNotEmpty) {
      final pairUri = Uri.parse(
        'hsbremote://pair?tv=tvos-sim&name=糖葫芦浏览器&host=$_pairHost&port=$_pairPort&token=$_pairToken&platform=tvos',
      );
      initiated = await coordinator.handleScannedPairingUrl(pairUri);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        if (coordinator.isBrowserConnected) break;
      }
    }
    expect(coordinator.isBrowserConnected, isTrue, reason: '未成功连接到 tvOS 糖葫芦浏览器');
    await _settle(tester, ms: 1000);

    // 进入双栏全能遥控台
    await tester.tap(find.text('进入双栏全能遥控台'));
    await _settle(tester, ms: 1000);
    await _snapTv('tvos_live_01_start');
    await binding.takeScreenshot('tvos_live_01_remote');

    // 2. 点击「左」：焦点从「酷狗音乐」移动到「网易云音乐」
    debugPrint('[E2E_TVOS] Tap Left');
    await tester.tap(find.byIcon(CupertinoIcons.chevron_left));
    await _settle(tester, ms: 900);
    await _snapTv('tvos_live_02_left');

    // 3. 点击「OK」：直接打开聚焦的「网易云音乐」进入网页浏览器
    debugPrint('[E2E_TVOS] Tap OK (open focused card)');
    await tester.tap(find.text('OK'));
    await _settle(tester, ms: 3500);
    await _snapTv('tvos_live_03_webview');

    // 4. 在网页视图内通过遥控器发送 open_url 跳转到 apple.com/cn
    debugPrint('[E2E_TVOS] Send open_url https://www.apple.com/cn/');
    coordinator.launchApp(bundleId: '', url: 'https://www.apple.com/cn/');
    await _settle(tester, ms: 4000);
    await _snapTv('tvos_live_04_apple');

    // 5. 切到触控板 Tab 并发送光标移动 + 下滑滚动
    await tester.tap(find.text('触控').first);
    await _settle(tester, ms: 700);
    coordinator.sendCursorPan(60, 40);
    coordinator.sendScroll(0, -180);
    await _settle(tester, ms: 1200);
    await _snapTv('tvos_live_05_touchpad');
    await binding.takeScreenshot('tvos_live_05_touchpad');

    // 6. 发送菜单返回指令（或返回上一页）验证闭环
    debugPrint('[E2E_TVOS] Send menu/back');
    coordinator.sendSystemKey(SystemKey.menu);
    await _settle(tester, ms: 1500);
    await _snapTv('tvos_live_06_after_back');
  });
}
