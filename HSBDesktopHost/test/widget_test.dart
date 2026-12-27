import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_desktop_host/bridge/desktop_native_bridge.dart';
import 'package:hsb_desktop_host/main.dart';
import 'package:hsb_desktop_host/state/host_controller.dart';

class _FakeBridge extends DesktopNativeBridge {
  _FakeBridge() : super(bindMethodChannel: false);

  bool shownMainWindow = false;
  bool hiddenToTray = false;

  @override
  Future<void> showMainWindow() async {
    shownMainWindow = true;
  }

  @override
  Future<void> hideToTray() async {
    hiddenToTray = true;
  }

  String lastTrayPin = '';
  int lastTrayPort = 0;

  @override
  Future<void> updateTrayStatus({
    required int connectedCount,
    required bool monitoring,
    required bool privacyPaused,
    required String hostName,
    required String ip,
    int port = 56890,
    String pin = '',
    bool permissionsMissing = false,
  }) async {
    lastTrayPin = pin;
    lastTrayPort = port;
  }

  @override
  Future<void> restartApp() async {}
}

void main() {
  testWidgets('Minimal desktop home keeps settings in subpages and supports tray menu deep jumps', (WidgetTester tester) async {
    final bridge = _FakeBridge();
    final controller = HostController(nativeBridge: bridge);
    await tester.pumpWidget(TanghuluDesktopApp(controller: controller));

    // 极简首页仅展示标题、配对核心卡与二级页面入口，不将控制/授权/遥测/AI大表单直接堆在首页
    expect(find.text('糖葫芦遥控器'), findsOneWidget);
    expect(find.text('手机端扫码 / 配对码连接'), findsOneWidget);
    expect(find.text('控制与授权'), findsOneWidget);
    expect(find.text('系统权限体检中心'), findsNothing);
    expect(find.text('连接与指令审计日志'), findsNothing);

    // 模拟从状态栏弹出菜单点击“控制、安全与权限授权...”
    await controller.handleTrayAction('open_security');
    await tester.pumpAndSettle();
    expect(bridge.shownMainWindow, isTrue);
    expect(find.text('控制、安全与权限授权'), findsOneWidget);
    expect(find.text('系统权限体检中心'), findsOneWidget);

    // 模拟从状态栏弹出菜单切换到“AI 大模型同步设置...”
    await controller.handleTrayAction('open_ai');
    await tester.pumpAndSettle();
    expect(find.text('AI 大模型同步设置'), findsOneWidget);
    expect(find.textContaining('大模型 API 配置'), findsOneWidget);

    // 模拟从状态栏弹出菜单切换到“实时遥测与设备日志...”
    await controller.handleTrayAction('open_devices');
    await tester.pumpAndSettle();
    expect(find.text('实时遥测、设备与日志'), findsOneWidget);
    expect(find.text('本机真实运行遥测'), findsOneWidget);
    expect(find.text('连接与指令审计日志'), findsOneWidget);

    // 模拟从状态栏弹出菜单点击“打开主页”回到极简首页
    await controller.handleTrayAction('open_home');
    await tester.pumpAndSettle();
    expect(find.text('手机端扫码 / 配对码连接'), findsOneWidget);
    expect(find.text('系统权限体检中心'), findsNothing);

    // 回归验证：进入二级页后仅一次 pushReplacement 切页再立即点击回到首页（不得丢失路由状态）
    await controller.handleTrayAction('open_devices');
    await tester.pumpAndSettle();
    await controller.handleTrayAction('open_security');
    await tester.pumpAndSettle();
    await controller.handleTrayAction('open_home');
    await tester.pumpAndSettle();
    expect(find.text('手机端扫码 / 配对码连接'), findsOneWidget);
    expect(find.text('系统权限体检中心'), findsNothing);
    expect(find.text('连接与指令审计日志'), findsNothing);

    // 验证设备名脱敏显示规则及关闭脱敏切换
    expect(HostController.maskDeviceName('never88gone的Mac Studio'), 'ne****io');
    expect(HostController.maskDeviceName('iPhone 18 Pro'), 'iP****ro');
    expect(HostController.maskDeviceName('never88gone的Mac Studio', enabled: false), 'never88gone的Mac Studio');

    // 验证托盘刷新 PIN 同步刷新配对码与状态栏透传
    final oldPin = controller.pairingPin;
    await controller.handleTrayAction('refresh_pin');
    expect(bridge.lastTrayPin, controller.pairingPin);
    expect(bridge.lastTrayPort, controller.controlPort);
    expect(controller.auditLogs.isNotEmpty, isTrue);
    expect(oldPin.length, 6);
  });
}
