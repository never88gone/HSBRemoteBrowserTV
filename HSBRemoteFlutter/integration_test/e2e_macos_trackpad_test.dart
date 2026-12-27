import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_remote_flutter/app/app.dart';
import 'package:hsb_remote_flutter/data/protocols/coordinator/dual_mode_remote_coordinator.dart';
import 'package:hsb_remote_flutter/ui/features/remote/widgets/modern_touchpad_view.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

const String _host = String.fromEnvironment('MAC_HOST', defaultValue: '127.0.0.1');
const String _pin = String.fromEnvironment('MAC_PIN', defaultValue: '');

Future<void> _settle(WidgetTester tester, {int ms = 600}) async {
  final steps = (ms / 100).ceil();
  for (var i = 0; i < steps; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await tester.pump();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Flutter iOS 客户端在模拟器中连接 macOS 并验证完整触控板控制链路', (tester) async {
    expect(_pin.length, 6, reason: '请通过 --dart-define=MAC_PIN=XXXXXX 传入 macOS 6位配对码');

    await tester.pumpWidget(
      const HSBRemoteApp(
        showLaunchSplash: false,
        initialLocale: Locale('zh'),
      ),
    );
    await _settle(tester, ms: 1000);
    await binding.convertFlutterSurfaceToImage();
    await _settle(tester, ms: 200);

    final ctx = tester.element(find.byType(Scaffold).first);
    final coordinator = Provider.of<DualModeRemoteCoordinator>(ctx, listen: false);
    String lastErr = '';
    final prevOnError = coordinator.desktopClient.onError;
    coordinator.desktopClient.onError = (e) {
      lastErr = e;
      debugPrint('[E2E_MAC] desktopClient.onError: $e');
      prevOnError?.call(e);
    };

    // 1. 模拟扫码 URI 配对连接到本地运行的真实 macOS 桌面宿主
    final ok = await coordinator.handleScannedPairingUrl(
      Uri.parse(
        'hsbremote://desktop?host=$_host&port=56890&streamPort=56891&name=MacStudioQA&os=macos&id=mac-e2e-host&pin=$_pin',
      ),
    );
    expect(ok, isTrue);

    for (var i = 0; i < 40 && !coordinator.desktopClient.isConnected; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await tester.pump();
    }
    expect(
      coordinator.desktopClient.isConnected,
      isTrue,
      reason: '未成功连入 macOS TLS 控制通道 (lastErr=$lastErr, isPairing=${coordinator.desktopClient.isPairing})',
    );
    expect(coordinator.isTargetDesktopHost, isTrue);

    // 2. 从首页点击进入桌面遥控器 & 触控板页
    await tester.tap(find.text('进入双栏全能遥控台'));
    await _settle(tester, ms: 900);

    expect(find.byType(ModernTouchpadView), findsOneWidget);
    expect(find.text('Esc'), findsOneWidget);
    expect(find.text('复制'), findsOneWidget);
    expect(find.text('中键'), findsOneWidget);

    // 3. 在真实触控板 UI 上执行单指移动、双指滚动、双指右击与长按左键拖拽
    final padArea = tester.getCenter(find.byType(ModernTouchpadView));

    // 单指平移光标
    await tester.drag(find.byType(ModernTouchpadView), const Offset(48, 24));
    await _settle(tester, ms: 250);

    // 双指质心滚动
    final f1 = await tester.startGesture(padArea + const Offset(-32, 0), pointer: 201);
    final f2 = await tester.startGesture(padArea + const Offset(32, 0), pointer: 202);
    await f1.moveBy(const Offset(0, 26));
    await f2.moveBy(const Offset(0, 26));
    await f1.up();
    await f2.up();
    await _settle(tester, ms: 300);

    // 长按 380ms 触发左键拖拽并移动释放
    final dragG = await tester.startGesture(padArea, pointer: 203);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    await tester.pump();
    expect(find.textContaining('正在拖拽窗口'), findsOneWidget);
    await dragG.moveBy(const Offset(24, -12));
    await dragG.up();
    await _settle(tester, ms: 300);

    // 点击顶部 Esc 与 底部 中键
    await tester.tap(find.text('Esc'));
    await tester.tap(find.text('中键'));
    await _settle(tester, ms: 250);

    await binding.takeScreenshot('flutter_ios_desktop_trackpad');

    // 4. 切换到「面板」验证收到真实 macOS 遥测，并切换「监控」接收画面流
    await tester.tap(find.text('面板'));
    await _settle(tester, ms: 1200);
    expect(find.textContaining('%'), findsWidgets);
    await binding.takeScreenshot('flutter_ios_desktop_panel');

    await tester.tap(find.text('监控'));
    await _settle(tester, ms: 1400);
    expect(coordinator.desktopClient.isMonitoring, isTrue);
    expect(coordinator.desktopClient.currentMonitorFrame, isNotNull);
    await binding.takeScreenshot('flutter_ios_desktop_monitor');

    // 5. 断开并测试已保存 deviceToken 免密自动重连
    await coordinator.desktopClient.disconnect();
    await coordinator.desktopClient.connect(
      host: _host,
      controlPort: 56890,
      streamPort: 56891,
      deviceName: 'MacStudioQA',
      osName: 'macos',
      hostId: 'mac-e2e-host',
    );
    for (var i = 0; i < 40 && !coordinator.desktopClient.isConnected; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await tester.pump();
    }
    expect(coordinator.desktopClient.isConnected, isTrue, reason: 'deviceToken 免密重连失败 (lastErr=$lastErr)');

    await coordinator.disconnectAll();
    await _settle(tester, ms: 300);
  });
}
