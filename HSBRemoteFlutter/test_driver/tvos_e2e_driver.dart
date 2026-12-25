import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

const String _outDir =
    '/Users/never88gone/.gemini/antigravity/brain/20976175-9805-4274-b879-8d8443788f3d';
const String _tvSimUdid = '2D47BBDE-A3DA-4DC8-9390-98B345792CAB';

Future<void> main() async {
  // 本地实时抓图服务：收到 iOS 测试端 GET /snap?name=xxx 后立即同步截取 tvOS 画面
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 49876);
  server.listen((HttpRequest req) {
    final name = req.uri.queryParameters['name'] ?? 'snap';
    if (req.uri.path == '/snap') {
      final tvOut = '$_outDir/${name}_tv.png';
      final res = Process.runSync('xcrun', [
        'simctl',
        'io',
        _tvSimUdid,
        'screenshot',
        tvOut,
      ]);
      stdout.writeln('[tvos_snap] $name -> exit=${res.exitCode} ($tvOut)');
      req.response
        ..statusCode = res.exitCode == 0 ? 200 : 500
        ..write('ok:${res.exitCode}');
    } else {
      req.response.statusCode = 404;
    }
    req.response.close();
  });

  try {
    await integrationDriver(
      onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
        final dir = Directory(_outDir);
        if (!dir.existsSync()) dir.createSync(recursive: true);
        File('$_outDir/${name}_ios.png').writeAsBytesSync(bytes);
        return true;
      },
    );
  } finally {
    await server.close(force: true);
  }
}
