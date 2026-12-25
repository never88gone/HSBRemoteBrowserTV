import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

const String _outDir =
    '/Users/never88gone/.gemini/antigravity/brain/20976175-9805-4274-b879-8d8443788f3d';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('$_outDir/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      return true;
    },
  );
}
