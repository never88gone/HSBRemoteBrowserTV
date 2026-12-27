import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';
import 'package:hsb_remote_flutter/data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import 'package:hsb_remote_flutter/data/protocols/screen/screen_commands.dart';
import 'package:hsb_remote_flutter/data/repositories/iptv_repository.dart';
import 'package:hsb_remote_flutter/domain/models/remote_constants.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

const String _pairHost = String.fromEnvironment('PAIR_HOST', defaultValue: '127.0.0.1');
const String _pairPort = String.fromEnvironment('PAIR_PORT', defaultValue: '56789');
const String _pairToken = String.fromEnvironment('PAIR_TOKEN');

Future<void> _settle(WidgetTester tester, {int ms = 800}) async {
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
    debugPrint('[MODES_E2E] _snapTv($name) failed: $e');
  } finally {
    client.close();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('验证多种控制模式联动 tvOS 糖葫芦浏览器', (tester) async {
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
    final iptvRepo = Provider.of<IPTVRepository>(ctx, listen: false);

    // 0. 恢复长期 TLS 1.2 PSK 配对，无凭据则回退至一次性 Token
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
    expect(coordinator.isBrowserConnected, isTrue, reason: '未能通过 TLS 1.2 PSK 连接到 tvOS');
    await _settle(tester, ms: 1000);

    // 进入双栏全能遥控台
    await tester.tap(find.text('进入双栏全能遥控台'));
    await _settle(tester, ms: 1000);

    // === 模式 1：系统 / D-Pad 遥控模式 ===
    debugPrint('[MODES_E2E] Mode 1: System / D-Pad');
    await _snapTv('modes_01_before_ok');
    await binding.takeScreenshot('modes_01_dpad');
    // 跳过「注意事项」-> 向下滚动到「下一步」并点击，再点击「继续使用」
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
      await _settle(tester, ms: 250);
    }
    await tester.tap(find.text('OK'));
    await _settle(tester, ms: 1000);
    await _snapTv('modes_01_after_next');
    await tester.tap(find.text('OK'));
    await _settle(tester, ms: 1200);
    await _snapTv('modes_01_home_entered');
    // 方向键：下 -> 右 -> 右
    await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
    await _settle(tester, ms: 500);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
    await _settle(tester, ms: 500);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
    await _settle(tester, ms: 600);
    await _snapTv('modes_01_dpad_focus');

    // 侧边栏开关（show_menu）
    debugPrint('[MODES_E2E] Mode 1b: Sidebar show_menu');
    coordinator.sendBrowserMenu();
    await _settle(tester, ms: 1000);
    await _snapTv('modes_01_sidebar');
    coordinator.sendSystemKey(SystemKey.menu);
    await _settle(tester, ms: 800);

    // 打开当前聚焦卡片进入网页浏览器
    await tester.tap(find.text('OK'));
    await _settle(tester, ms: 3200);
    await _snapTv('modes_01_after_enter_web');

    // === 模式 2：应用生态 / open_url 推送 ===
    debugPrint('[MODES_E2E] Mode 2: App Grid / open_url');
    await tester.tap(find.text('应用生态').first);
    await _settle(tester, ms: 800);
    await binding.takeScreenshot('modes_02_apps');
    coordinator.launchApp(bundleId: '', url: 'https://www.apple.com/cn/');
    await _settle(tester, ms: 3500);
    await _snapTv('modes_02_open_url');

    // === 模式 3：触控板模式（光标、点击、滚动、缩放、刷新）===
    debugPrint('[MODES_E2E] Mode 3: Touchpad');
    await tester.tap(find.text('遥控').first);
    await _settle(tester, ms: 600);
    await tester.tap(find.text('触控').first);
    await _settle(tester, ms: 700);
    await binding.takeScreenshot('modes_03_touchpad');
    coordinator.sendCursorPan(50, 35);
    await _settle(tester, ms: 300);
    coordinator.sendScroll(0, -160);
    await _settle(tester, ms: 600);
    coordinator.sendZoom(1.15);
    await _settle(tester, ms: 800);
    await _snapTv('modes_03_touchpad_zoom');
    // 复位缩放并点击导航栏刷新
    coordinator.sendZoom(1.0 / 1.15);
    await _settle(tester, ms: 300);
    coordinator.sendPageAction(PageAction.reload);
    await _settle(tester, ms: 1500);

    // === 模式 4：键盘文本输入模式（execute_js）===
    debugPrint('[MODES_E2E] Mode 4: Keyboard input');
    coordinator.sendTextInput('tanghulu');
    await _settle(tester, ms: 500);
    coordinator.sendSpecialKey(SpecialKey.backspace);
    await _settle(tester, ms: 500);

    // === 模式 5：演讲 / PDF 标注模式（激光笔 + 画板标注）===
    debugPrint('[MODES_E2E] Mode 5: PDF / Presentation');
    await tester.tap(find.text('演讲').first);
    await _settle(tester, ms: 700);
    await binding.takeScreenshot('modes_04_pdf');
    coordinator.screenClient.send(
      HSBScreenCommand.pdfDraw(
        type: HSBDrawConstants.typeBegan,
        x: 0.3,
        y: 0.3,
        color: HSBDrawConstants.colorRed,
        width: 5.0,
        isLaser: true,
      ),
    );
    coordinator.screenClient.send(
      HSBScreenCommand.pdfDraw(
        type: HSBDrawConstants.typeMoved,
        x: 0.5,
        y: 0.45,
        color: HSBDrawConstants.colorRed,
        width: 5.0,
        isLaser: true,
      ),
    );
    await _settle(tester, ms: 700);
    await _snapTv('modes_04_pdf_laser');
    coordinator.screenClient.send(
      HSBScreenCommand.pdfDraw(
        type: HSBDrawConstants.typeEnded,
        x: 0.5,
        y: 0.45,
        color: HSBDrawConstants.colorRed,
        width: 5.0,
        isLaser: true,
      ),
    );
    await _settle(tester, ms: 300);
    coordinator.screenClient.send(
      HSBScreenCommand.pdfDraw(
        type: HSBDrawConstants.typeClear,
        isLaser: true,
      ),
    );

    // === 模式 6：IPTV 遥控模式 ===
    debugPrint('[MODES_E2E] Mode 6: IPTV');
    await tester.tap(find.text('IPTV').first);
    await _settle(tester, ms: 800);
    await binding.takeScreenshot('modes_05_iptv');
    iptvRepo.refreshCatalog();
    iptvRepo.volumeUp();
    iptvRepo.volumeDown();
    iptvRepo.toggleMute();
    iptvRepo.channelUp();
    iptvRepo.openEpg();
    await _settle(tester, ms: 1000);
    await _snapTv('modes_05_iptv_sent');

    // === 模式 7：切回系统模式，测试播放/暂停与返回上一页 ===
    debugPrint('[MODES_E2E] Mode 7: Switch back & Media/Back');
    await tester.tap(find.text('系统').first);
    await _settle(tester, ms: 600);
    coordinator.sendSystemKey(SystemKey.playPause);
    await _settle(tester, ms: 500);
    coordinator.sendPageAction(PageAction.back);
    await _settle(tester, ms: 1200);
    await _snapTv('modes_06_after_back');
    debugPrint('[MODES_E2E] ALL_MODES_FINISHED');
  });
}
