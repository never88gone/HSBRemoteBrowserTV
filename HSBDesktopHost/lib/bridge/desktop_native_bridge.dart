import 'dart:async';
import 'package:flutter/services.dart';
import '../models/desktop_models.dart';

class ScreenCaptureResult {
  final int displayId;
  final int width;
  final int height;
  final Uint8List jpeg;

  const ScreenCaptureResult({
    required this.displayId,
    required this.width,
    required this.height,
    required this.jpeg,
  });
}

/// 统一桥接 macOS (Swift) 与 Windows (Win32 C++) 底层系统能力
class DesktopNativeBridge {
  static const MethodChannel _channel = MethodChannel('com.never88gone.thlbrowserios/desktop_native');

  void Function(String action)? onTrayAction;

  DesktopNativeBridge({bool bindMethodChannel = true}) {
    if (bindMethodChannel) {
      _channel.setMethodCallHandler(_handleNativeCallback);
    }
  }

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onTrayAction') {
      final args = call.arguments as Map?;
      final action = args?['action'] as String? ?? '';
      onTrayAction?.call(action);
    }
    return null;
  }

  Future<Map<String, dynamic>> getPlatformInfo() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('getPlatformInfo');
    return res ?? <String, dynamic>{};
  }

  Future<SystemPermissionStatus> checkPermissions() async {
    final res = await _channel.invokeMapMethod<dynamic, dynamic>('checkPermissions');
    return SystemPermissionStatus.fromMap(res ?? {});
  }

  Future<void> requestAccessibilityPermission() async {
    await _channel.invokeMethod('requestAccessibilityPermission');
  }

  Future<void> requestScreenRecordingPermission() async {
    await _channel.invokeMethod('requestScreenRecordingPermission');
  }

  Future<void> revealAppInFinder() async {
    await _channel.invokeMethod('revealAppInFinder');
  }

  Future<void> openFirewallSettings() async {
    await _channel.invokeMethod('openFirewallSettings');
  }

  Future<bool> setAutoLaunch(bool enabled) async {
    final ok = await _channel.invokeMethod<bool>('setAutoLaunch', {'enabled': enabled});
    return ok ?? false;
  }

  Future<void> startBonjour({
    required String name,
    required int port,
    required Map<String, String> txt,
  }) async {
    await _channel.invokeMethod('startBonjour', {
      'name': name,
      'port': port,
      'txt': txt,
    });
  }

  Future<void> stopBonjour() async {
    await _channel.invokeMethod('stopBonjour');
  }

  Future<void> moveCursor(double dx, double dy) async {
    await _channel.invokeMethod('moveCursor', {'dx': dx, 'dy': dy});
  }

  Future<void> mouseClick(String button, {int count = 1}) async {
    await _channel.invokeMethod('mouseClick', {'button': button, 'count': count});
  }

  Future<void> mouseDrag(String state, double dx, double dy) async {
    await _channel.invokeMethod('mouseDrag', {'state': state, 'dx': dx, 'dy': dy});
  }

  Future<void> mouseScroll(double dx, double dy) async {
    await _channel.invokeMethod('mouseScroll', {'dx': dx, 'dy': dy});
  }

  Future<void> mouseZoom(double scale) async {
    await _channel.invokeMethod('mouseZoom', {'scale': scale});
  }

  Future<void> inputText(String text) async {
    await _channel.invokeMethod('inputText', {'text': text});
  }

  Future<void> sendKey(String key, {List<String> modifiers = const []}) async {
    await _channel.invokeMethod('sendKey', {'key': key, 'modifiers': modifiers});
  }

  Future<Map<String, dynamic>> getTelemetry() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('getTelemetry');
    return res ?? <String, dynamic>{};
  }

  Future<void> setVolume(double value) async {
    await _channel.invokeMethod('setVolume', {'value': value.clamp(0.0, 1.0)});
  }

  Future<void> setMute(bool muted) async {
    await _channel.invokeMethod('setMute', {'muted': muted});
  }

  Future<void> setBrightness(double value) async {
    await _channel.invokeMethod('setBrightness', {'value': value.clamp(0.05, 1.0)});
  }

  Future<bool> executePower(String action) async {
    final ok = await _channel.invokeMethod<bool>('executePower', {'action': action});
    return ok ?? false;
  }

  Future<String> getClipboard() async {
    return await _channel.invokeMethod<String>('getClipboard') ?? '';
  }

  Future<void> setClipboard(String text) async {
    await _channel.invokeMethod('setClipboard', {'text': text});
  }

  Future<bool> launchApp(String identifier) async {
    final ok = await _channel.invokeMethod<bool>('launchApp', {'identifier': identifier});
    return ok ?? false;
  }

  Future<ScreenCaptureResult?> captureScreenFrame({
    required int displayId,
    required int maxWidth,
    required int quality,
  }) async {
    final res = await _channel.invokeMapMethod<dynamic, dynamic>('captureScreenFrame', {
      'displayId': displayId,
      'maxWidth': maxWidth,
      'quality': quality,
    });
    if (res == null) return null;
    final bytes = res['jpeg'];
    if (bytes is! Uint8List || bytes.isEmpty) return null;
    return ScreenCaptureResult(
      displayId: (res['displayId'] as num?)?.toInt() ?? displayId,
      width: (res['width'] as num?)?.toInt() ?? 0,
      height: (res['height'] as num?)?.toInt() ?? 0,
      jpeg: bytes,
    );
  }

  Future<void> tapScreenRatio({
    required int displayId,
    required double xRatio,
    required double yRatio,
    String button = 'left',
    int count = 1,
  }) async {
    await _channel.invokeMethod('tapScreenRatio', {
      'displayId': displayId,
      'xRatio': xRatio.clamp(0.0, 1.0),
      'yRatio': yRatio.clamp(0.0, 1.0),
      'button': button,
      'count': count,
    });
  }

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
    await _channel.invokeMethod('updateTrayStatus', {
      'connectedCount': connectedCount,
      'monitoring': monitoring,
      'privacyPaused': privacyPaused,
      'hostName': hostName,
      'ip': ip,
      'port': port,
      'pin': pin,
      'permissionsMissing': permissionsMissing,
    });
  }

  Future<void> restartApp() async {
    await _channel.invokeMethod('restartApp');
  }

  Future<void> showMainWindow() async {
    await _channel.invokeMethod('showMainWindow');
  }

  Future<void> hideToTray() async {
    await _channel.invokeMethod('hideToTray');
  }
}
