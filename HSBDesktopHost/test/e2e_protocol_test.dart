import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hsb_desktop_host/bridge/desktop_native_bridge.dart';
import 'package:hsb_desktop_host/models/desktop_models.dart';
import 'package:hsb_desktop_host/security/tls_identity_manager.dart';
import 'package:hsb_desktop_host/server/desktop_host_server.dart';
import 'package:hsb_desktop_host/storage/host_storage.dart';

class _RecordingNativeBridge extends DesktopNativeBridge {
  _RecordingNativeBridge() : super(bindMethodChannel: false);

  final List<String> recordedCalls = [];
  String clipboardText = 'desktop-clip-initial';
  double volume = 0.45;
  bool muted = false;

  @override
  Future<Map<String, dynamic>> getTelemetry() async {
    return {
      'cpuPercent': 24.5,
      'memoryPercent': 61.2,
      'memoryUsedGB': 9.8,
      'memoryTotalGB': 16.0,
      'netDownBps': 204800,
      'netUpBps': 40960,
      'volume': volume,
      'muted': muted,
      'brightness': 0.8,
      'displays': [
        {'id': 0, 'name': '主显示器', 'width': 2560, 'height': 1440},
        {'id': 1, 'name': '副屏', 'width': 1920, 'height': 1080},
      ],
    };
  }

  @override
  Future<void> moveCursor(double dx, double dy) async {
    recordedCalls.add('moveCursor:$dx,$dy');
  }

  @override
  Future<void> mouseClick(String button, {int count = 1}) async {
    recordedCalls.add('mouseClick:$button:$count');
  }

  @override
  Future<void> sendKey(String key, {List<String> modifiers = const []}) async {
    recordedCalls.add('sendKey:$key:${modifiers.join("+")}');
  }

  @override
  Future<void> inputText(String text) async {
    recordedCalls.add('inputText:$text');
  }

  @override
  Future<bool> executePower(String action) async {
    recordedCalls.add('executePower:$action');
    return true;
  }

  @override
  Future<String> getClipboard() async => clipboardText;

  @override
  Future<void> setClipboard(String text) async {
    clipboardText = text;
    recordedCalls.add('setClipboard:$text');
  }

  @override
  Future<ScreenCaptureResult?> captureScreenFrame({
    required int displayId,
    required int maxWidth,
    required int quality,
  }) async {
    // 构造一个最小的 JPEG 幻数负载供协议与二进制帧头验证
    final payload = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, displayId, quality & 0xFF, 0xFF, 0xD9]);
    return ScreenCaptureResult(
      displayId: displayId,
      width: maxWidth,
      height: (maxWidth * 9 ~/ 16),
      jpeg: payload,
    );
  }

  @override
  Future<void> tapScreenRatio({
    required int displayId,
    required double xRatio,
    required double yRatio,
    String button = 'left',
    int count = 1,
  }) async {
    recordedCalls.add('tapScreenRatio:$displayId:$xRatio,$yRatio:$button:$count');
  }
}

void main() {
  test('TLS dual-channel server handles PIN pairing, token auth, security gates and HSBF stream frames', () async {
    final tempDir = await Directory.systemTemp.createTemp('hsb_e2e_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final storage = HostStorage(overrideDir: tempDir);
    await storage.init();
    final identity = await TlsIdentityManager.loadOrCreate(storageDir: tempDir);
    final bridge = _RecordingNativeBridge();

    const pin = '849201';
    late DesktopHostServer server;
    server = DesktopHostServer(
      storage: storage,
      nativeBridge: bridge,
      osName: 'macos',
      archName: 'arm64',
      hostName: 'TestHost-Mac',
      pinProvider: () => pin,
      hostIpResolver: (_) => '192.168.1.99',
      onDevicePaired: (device) async {
        storage.trustedDevices.removeWhere((d) => d.clientId == device.clientId);
        storage.trustedDevices.add(device);
        await storage.save();
      },
      onAuditLog: (_, _, {bool isWarning = false}) {},
      onConnectionsChanged: () {},
    );

    await server.start(identity);
    addTearDown(() async => server.stop());

    // 工具：构建核验服务端自签证书指纹的 HttpClient / SecureSocket
    HttpClient makePinnedHttpClient() {
      final client = HttpClient();
      client.badCertificateCallback = (X509Certificate cert, String host, int port) {
        final actualFp = sha256.convert(cert.der).toString().toLowerCase();
        return actualFp == identity.certSha256Hex.toLowerCase();
      };
      return client;
    }

    // 1. 首次连接（无 token）应当收到 auth_required -> 使用错误 PIN 被拒 -> 正确 PIN 签发 deviceToken
    final httpClient1 = makePinnedHttpClient();
    final ws1 = await WebSocket.connect(
      'wss://127.0.0.1:${server.controlPort}/ws',
      customClient: httpClient1,
    );
    final queue1 = StreamIterator<dynamic>(ws1);

    ws1.add(jsonEncode({
      'type': 'hello',
      'clientId': 'ios-client-1',
      'deviceName': 'iPhone 16 Pro',
      'protocolVersion': '1.0',
    }));

    expect(await queue1.moveNext(), isTrue);
    final firstMsg = jsonDecode(queue1.current as String) as Map<String, dynamic>;
    expect(firstMsg['type'], 'auth_required');

    // 错误 PIN
    ws1.add(jsonEncode({
      'type': 'pair',
      'clientId': 'ios-client-1',
      'deviceName': 'iPhone 16 Pro',
      'pin': '000000',
    }));
    expect(await queue1.moveNext(), isTrue);
    final badPinResp = jsonDecode(queue1.current as String) as Map<String, dynamic>;
    expect(badPinResp['type'], 'auth_failed');

    // 正确 PIN
    ws1.add(jsonEncode({
      'type': 'pair',
      'clientId': 'ios-client-1',
      'deviceName': 'iPhone 16 Pro',
      'pin': pin,
    }));
    expect(await queue1.moveNext(), isTrue);
    final okResp = jsonDecode(queue1.current as String) as Map<String, dynamic>;
    expect(okResp['type'], 'auth_ok');
    final issuedToken = okResp['deviceToken'] as String?;
    expect(issuedToken, isNotNull);
    expect(issuedToken!.isNotEmpty, isTrue);

    await ws1.close();
    httpClient1.close(force: true);

    // 2. 使用签发后的 deviceToken 免密续连
    final httpClient2 = makePinnedHttpClient();
    final ws2 = await WebSocket.connect(
      'wss://127.0.0.1:${server.controlPort}/ws',
      customClient: httpClient2,
    );
    final incoming2 = <Map<String, dynamic>>[];
    final sub2 = ws2.listen((data) {
      if (data is String) {
        incoming2.add(jsonDecode(data) as Map<String, dynamic>);
      }
    });

    ws2.add(jsonEncode({
      'type': 'auth',
      'clientId': 'ios-client-1',
      'deviceName': 'iPhone 16 Pro',
      'deviceToken': issuedToken,
    }));

    Future<Map<String, dynamic>> waitForMessage(String expectedType) async {
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (DateTime.now().isBefore(deadline)) {
        final idx = incoming2.indexWhere((m) => m['type'] == expectedType);
        if (idx >= 0) {
          return incoming2.removeAt(idx);
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      fail('Timed out waiting for $expectedType, received: $incoming2');
    }

    final authOk2 = await waitForMessage('auth_ok');
    expect(authOk2['hostInfo']['hostName'], 'TestHost-Mac');

    // 3. 测试输入控制、剪贴板以及高危权限安全拦截
    ws2.add(jsonEncode({'type': 'cursor.move', 'dx': 12.5, 'dy': -4.0}));
    ws2.add(jsonEncode({'type': 'mouse.click', 'button': 'left', 'count': 2}));
    ws2.add(jsonEncode({'type': 'keyboard.text', 'text': '你好桌面'}));
    ws2.add(jsonEncode({'type': 'system.power', 'action': 'shutdown'}));

    final powerDenied = await waitForMessage('action_result');
    expect(powerDenied['ok'], isFalse);
    expect(bridge.recordedCalls.any((c) => c.startsWith('executePower')), isFalse);

    ws2.add(jsonEncode({'type': 'monitor.tap', 'displayId': 0, 'xRatio': 0.5, 'yRatio': 0.5}));
    final tapDenied = await waitForMessage('action_result');
    expect(tapDenied['ok'], isFalse);

    // 剪贴板读写
    ws2.add(jsonEncode({'type': 'system.clipboardGet'}));
    final clipMsg = await waitForMessage('clipboard_data');
    expect(clipMsg['text'], 'desktop-clip-initial');

    // 开启电源开关后验证放行
    storage.permissions = storage.permissions.copyWith(allowPowerDangerous: true);
    server.broadcastPermissions();
    final permEvt = await waitForMessage('permissions_changed');
    expect(permEvt['permissions']['allowPowerDangerous'], isTrue);

    ws2.add(jsonEncode({'type': 'system.power', 'action': 'sleep'}));
    final powerOk = await waitForMessage('action_result');
    expect(powerOk['ok'], isTrue);
    expect(bridge.recordedCalls, contains('executePower:sleep'));
    expect(bridge.recordedCalls, contains('moveCursor:12.5,-4.0'));
    expect(bridge.recordedCalls, contains('mouseClick:left:2'));
    expect(bridge.recordedCalls, contains('inputText:你好桌面'));

    // 4. 测试 1Hz 遥测推送
    final telemetryMsg = await waitForMessage('telemetry');
    expect(telemetryMsg['cpuPercent'], 24.5);

    // 5. 测试 TLS TCP 二进制屏幕流通道（HSBF 20字节帧头 + JPEG payload）
    final streamSocket = await SecureSocket.connect(
      '127.0.0.1',
      server.streamPort,
      onBadCertificate: (X509Certificate cert) {
        return sha256.convert(cert.der).toString().toLowerCase() ==
            identity.certSha256Hex.toLowerCase();
      },
    );
    addTearDown(() async => streamSocket.close());

    final streamBytes = <int>[];
    final streamSub = streamSocket.listen(streamBytes.addAll);
    streamSocket.write('${jsonEncode({'clientId': 'ios-client-1', 'deviceToken': issuedToken})}\n');
    await streamSocket.flush();

    // 等待 {"ok":true}\n
    final ackDeadline = DateTime.now().add(const Duration(seconds: 3));
    while (!streamBytes.contains(10) && DateTime.now().isBefore(ackDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final nlPos = streamBytes.indexOf(10);
    expect(nlPos, greaterThan(0));
    final streamAck = jsonDecode(utf8.decode(streamBytes.sublist(0, nlPos))) as Map<String, dynamic>;
    expect(streamAck['ok'], isTrue);
    streamBytes.removeRange(0, nlPos + 1);

    // 启动屏幕监控抓流
    ws2.add(jsonEncode({
      'type': 'monitor.start',
      'displayId': 1,
      'width': 960,
      'fps': 10,
      'quality': 65,
    }));

    // 等待至少一帧完整的 HSBF 包（20 字节头 + 8 字节 JPEG）
    final frameDeadline = DateTime.now().add(const Duration(seconds: 3));
    while (streamBytes.length < 28 && DateTime.now().isBefore(frameDeadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(streamBytes.length, greaterThanOrEqualTo(28));

    final header = ByteData.sublistView(Uint8List.fromList(streamBytes.sublist(0, 20)));
    expect(ascii.decode(streamBytes.sublist(0, 4)), 'HSBF');
    expect(header.getUint32(4, Endian.big), 1); // displayId
    expect(header.getUint16(8, Endian.big), 960); // width
    expect(header.getUint16(10, Endian.big), 540); // height
    final payloadLen = header.getUint32(12, Endian.big);
    expect(header.getUint32(16, Endian.big), greaterThanOrEqualTo(1)); // sequence
    expect(payloadLen, 8);
    expect(streamBytes.sublist(20, 20 + payloadLen), [0xFF, 0xD8, 0xFF, 0xE0, 1, 65, 0xFF, 0xD9]);

    ws2.add(jsonEncode({'type': 'monitor.stop'}));

    // 6. 验证大模型 API Key 配置加密同步与 localhost -> 局域网 IP 自动重写
    storage.llmConfig = const DesktopLlmConfig(
      enabled: true,
      providerId: 'ollama',
      endpoint: 'http://localhost:11434/v1',
      apiKey: 'sk-test-123456',
      model: 'qwen2.5:7b',
      avatarName: '小葫芦测试',
    );
    server.broadcastLlmConfig();
    final syncEvt = await waitForMessage('llm_config_sync');
    expect(syncEvt['config']['endpoint'], 'http://192.168.1.99:11434/v1');
    expect(syncEvt['config']['apiKey'], 'sk-test-123456');
    expect(syncEvt['config']['model'], 'qwen2.5:7b');
    expect(syncEvt['config']['avatarName'], '小葫芦测试');

    await streamSub.cancel();
    await sub2.cancel();
    await ws2.close();
    httpClient2.close(force: true);
  });
}
