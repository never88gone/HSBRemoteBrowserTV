import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';
import 'package:hsb_remote_flutter/data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

Future<void> _settleFrames(WidgetTester tester, {int count = 12}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ARB 多语言英文版界面验证与截图', (tester) async {
    await tester.pumpWidget(
      const HSBRemoteApp(
        showLaunchSplash: false,
        initialLocale: Locale('en'),
      ),
    );
    await _settleFrames(tester, count: 16);

    await binding.convertFlutterSurfaceToImage();
    await _settleFrames(tester, count: 4);

    // 1. 英文版首页
    await binding.takeScreenshot('v6_en_01_home');

    // 2. 尝试连接 TV 端
    final ctx = tester.element(find.byType(Scaffold).first);
    final coordinator = Provider.of<DualModeRemoteCoordinator>(ctx, listen: false);
    final keyHex = List.filled(32, '5a').join();
    final pairUri = Uri.parse(
      'hsbremote://pair?host=127.0.0.1&port=56789&id=AUTOMATION-VERIFIER-REAL&key=$keyHex&name=AndroidTV&platform=android',
    );
    await coordinator.handleScannedPairingUrl(pairUri);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      if (coordinator.isBrowserConnected) break;
    }

    // 3. 英文版遥控台
    await tester.tap(find.text('Open Dual-Mode Remote'));
    await _settleFrames(tester, count: 18);
    await binding.takeScreenshot('v6_en_02_remote');

    // 4. 英文版 IPTV
    await tester.tap(find.text('IPTV').first);
    await _settleFrames(tester, count: 10);
    await binding.takeScreenshot('v6_en_03_iptv');

    // 5. 返回首页 -> 英文版设置页（展示 App Language 切换项）
    await tester.tap(find.text('Back').first);
    await _settleFrames(tester, count: 16);
    await tester.tap(find.text('Settings').first);
    await _settleFrames(tester, count: 16);
    await binding.takeScreenshot('v6_en_04_settings');
  });
}
