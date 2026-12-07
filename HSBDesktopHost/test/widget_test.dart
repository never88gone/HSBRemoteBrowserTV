import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_desktop_host/main.dart';
import 'package:hsb_desktop_host/state/host_controller.dart';

void main() {
  testWidgets('Desktop host renders main header and pairing card', (WidgetTester tester) async {
    final controller = HostController();
    await tester.pumpWidget(TanghuluDesktopApp(controller: controller));
    expect(find.text('糖葫芦遥控器'), findsOneWidget);
    expect(find.text('手机端扫码 / 配对码连接'), findsOneWidget);
  });
}
