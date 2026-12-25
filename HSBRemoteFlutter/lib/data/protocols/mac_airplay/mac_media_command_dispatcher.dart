import 'dart:io';

import '../../services/platform_bridge.dart';

/// macOS 原生隔空播放媒体控制与端口 7000 探测分发器（移植自 `MacMediaCommandDispatcher.swift`）
class MacMediaCommandDispatcher {
  MacMediaCommandDispatcher._();

  static String currentTargetHost = '';
  static String currentTargetDeviceName = 'Mac';
  static bool isPlaying = false;
  static double currentVolume = 0.5;
  static bool isMuted = false;

  static Future<bool> verifyAirPlayReceiverService(String host) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty ||
        cleanHost == '127.0.0.1' ||
        cleanHost == 'localhost') {
      return false;
    }
    currentTargetHost = cleanHost;
    try {
      final socket = await Socket.connect(
        cleanHost,
        7000,
        timeout: const Duration(seconds: 2),
      );
      await socket.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> dispatchCommand(String action) async {
    switch (action) {
      case 'play_pause':
      case 'play':
      case 'pause':
        isPlaying = !isPlaying;
      case 'volume_up':
        currentVolume = (currentVolume + 0.06).clamp(0.0, 1.0);
        isMuted = false;
      case 'volume_down':
        currentVolume = (currentVolume - 0.06).clamp(0.0, 1.0);
      case 'mute':
        isMuted = !isMuted;
    }
    await PlatformBridge.instance.dispatchMacMediaCommand(action);
  }
}
