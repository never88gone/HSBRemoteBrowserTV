import 'dart:async';

import 'package:flutter/services.dart';

import '../../domain/models/remote_constants.dart';

/// 跨平台原生桥接层：
/// - mDNS / Bonjour 服务发现（Android NsdManager / iOS NWBrowser）
/// - TLS 1.2 PSK 长连接（Android BouncyCastle PSKTlsClient / iOS Network.framework）
/// - 触觉震动、系统媒体/音量、WatchConnectivity、快照保存、语音等原生能力
class PlatformBridge {
  PlatformBridge._();
  static final PlatformBridge instance = PlatformBridge._();

  final MethodChannel _method = const MethodChannel(
    HSBRemoteConstants.nativeMethodChannel,
  );
  final EventChannel _discoveryChannel = const EventChannel(
    HSBRemoteConstants.discoveryEventChannel,
  );
  final EventChannel _pskChannel = const EventChannel(
    HSBRemoteConstants.pskSocketEventChannel,
  );
  final EventChannel _watchChannel = const EventChannel(
    HSBRemoteConstants.watchEventChannel,
  );

  Stream<Map<dynamic, dynamic>>? _discoveryStream;
  Stream<Map<dynamic, dynamic>>? _pskStream;
  Stream<Map<dynamic, dynamic>>? _watchStream;

  Stream<Map<dynamic, dynamic>> get discoveryEvents =>
      _discoveryStream ??= _discoveryChannel
          .receiveBroadcastStream()
          .where((e) => e is Map)
          .cast<Map<dynamic, dynamic>>();

  Stream<Map<dynamic, dynamic>> get pskSocketEvents =>
      _pskStream ??= _pskChannel
          .receiveBroadcastStream()
          .where((e) => e is Map)
          .cast<Map<dynamic, dynamic>>();

  Stream<Map<dynamic, dynamic>> get watchEvents =>
      _watchStream ??= _watchChannel
          .receiveBroadcastStream()
          .where((e) => e is Map)
          .cast<Map<dynamic, dynamic>>();

  Future<bool> startDiscovery({List<String>? serviceTypes}) async {
    try {
      final ok = await _method.invokeMethod<bool>('startDiscovery', {
        'serviceTypes':
            serviceTypes ??
            const [
              HSBRemoteConstants.screenBonjourType,
              HSBRemoteConstants.desktopBonjourType,
              HSBRemoteConstants.androidTVRemoteBonjourType,
              HSBRemoteConstants.companionBonjourType,
              HSBRemoteConstants.airPlayBonjourType,
            ],
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopDiscovery() async {
    try {
      await _method.invokeMethod<void>('stopDiscovery');
    } catch (_) {}
  }

  Future<bool> connectPskSocket({
    required String host,
    required int port,
    required String identity,
    required Uint8List pskKey,
  }) async {
    try {
      final ok = await _method.invokeMethod<bool>('connectPskSocket', {
        'host': host,
        'port': port,
        'identity': identity,
        'pskKey': pskKey,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendPskData(Uint8List data) async {
    try {
      final ok = await _method.invokeMethod<bool>('sendPskData', {
        'data': data,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> disconnectPskSocket() async {
    try {
      await _method.invokeMethod<void>('disconnectPskSocket');
    } catch (_) {}
  }

  Future<void> triggerHaptic({String style = 'light'}) async {
    try {
      await _method.invokeMethod<void>('haptic', {'style': style});
    } catch (_) {
      switch (style) {
        case 'heavy':
          await HapticFeedback.heavyImpact();
        case 'medium':
          await HapticFeedback.mediumImpact();
        case 'selection':
          await HapticFeedback.selectionClick();
        default:
          await HapticFeedback.lightImpact();
      }
    }
  }

  Future<Map<String, dynamic>> getWatchStatus() async {
    try {
      final res = await _method.invokeMapMethod<String, dynamic>(
        'getWatchStatus',
      );
      return res ?? const {'supported': false, 'reachable': false, 'paired': false};
    } catch (_) {
      return const {'supported': false, 'reachable': false, 'paired': false};
    }
  }

  Future<bool> dispatchMacMediaCommand(String action) async {
    try {
      final ok = await _method.invokeMethod<bool>('dispatchMacMediaCommand', {
        'action': action,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getAirPlayRouteStatus() async {
    try {
      final res = await _method.invokeMapMethod<String, dynamic>(
        'getAirPlayRouteStatus',
      );
      return res ?? const {'active': false, 'outputName': ''};
    } catch (_) {
      return const {'active': false, 'outputName': ''};
    }
  }

  Future<bool> saveImageToPhotos(Uint8List bytes) async {
    try {
      final ok = await _method.invokeMethod<bool>('saveImageToPhotos', {
        'bytes': bytes,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> getInitialDeepLink() async {
    try {
      return await _method.invokeMethod<String>('getInitialDeepLink');
    } catch (_) {
      return null;
    }
  }

  Future<String> getDeviceName() async {
    try {
      final name = await _method.invokeMethod<String>('getDeviceName');
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } catch (_) {}
    return '糖葫芦遥控器';
  }

  Future<bool> speakText(String text, {String language = 'zh-CN'}) async {
    if (text.trim().isEmpty) return false;
    try {
      final ok = await _method.invokeMethod<bool>('speakText', {
        'text': text.trim(),
        'language': language,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _method.invokeMethod<void>('stopSpeaking');
    } catch (_) {}
  }

  Future<String?> recognizeSpeechOnce({String language = 'zh-CN'}) async {
    try {
      return await _method.invokeMethod<String>('recognizeSpeechOnce', {
        'language': language,
      });
    } catch (_) {
      return null;
    }
  }
}
