import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/desktop_models.dart';
import '../../../domain/models/remote_constants.dart';
import '../../services/platform_bridge.dart';
import '../../services/storage_service.dart';

/// 跨平台桌面宿主 (macOS & Windows `HSBDesktopHost`) 加密双通道客户端
/// 1. 控制与遥测通道：WSS (TLS WebSocket)
/// 2. 屏幕监控流通道：TLS Raw TCP + 20 字节 'HSBF' 二进制帧流
class DesktopHostClient extends ChangeNotifier {
  DesktopHostClient({
    StorageService? storage,
    PlatformBridge? bridge,
  }) : _storage = storage ?? StorageService(),
       _bridge = bridge ?? PlatformBridge.instance {
    _loadCachedLlmConfig();
  }

  final StorageService _storage;
  final PlatformBridge _bridge;

  bool isConnected = false;
  bool isConnecting = false;
  bool isPairing = false;
  String? currentHost;
  String? currentDeviceName;
  String currentOsName = 'desktop';
  int currentControlPort = HSBRemoteConstants.desktopDefaultControlPort;
  int currentStreamPort = HSBRemoteConstants.desktopDefaultStreamPort;

  DesktopHostTelemetry telemetry = DesktopHostTelemetry();
  DesktopHostPermissions permissions = const DesktopHostPermissions();
  String latestClipboardText = '';
  String? lastActionNotice;
  DesktopSyncedLlmConfig? syncedLlmConfig;

  bool isMonitoring = false;
  Uint8List? currentMonitorFrame;
  String currentMonitorResolution = '';
  int measuredMonitorFps = 0;
  int selectedDisplayId = 0;
  DesktopMonitorQualityPreset selectedQualityPreset =
      DesktopMonitorQualityPreset.balanced;

  WebSocket? _controlSocket;
  SecureSocket? _streamSocket;
  final BytesBuilder _streamBuffer = BytesBuilder(copy: false);
  bool _streamHandshakeDone = false;
  Timer? _heartbeatTimer;

  String? _activeHostId;
  String? _activeToken;
  String? _pendingPin;
  String? _expectedFingerprint;
  bool _disposed = false;
  int _fpsCounter = 0;
  DateTime _fpsLastTick = DateTime.now();

  void Function(String error)? onError;
  void Function()? onPairingRequired;
  void Function(DesktopSyncedLlmConfig config)? onLlmConfigSynced;

  Future<void> _loadCachedLlmConfig() async {
    final json = await _storage.loadSyncedLlmConfig();
    if (json != null) {
      syncedLlmConfig = DesktopSyncedLlmConfig.fromJson(json);
      notifyListeners();
    }
  }

  String _hostKey({String? hostId, required String host, required String name}) {
    if (hostId != null && hostId.isNotEmpty) return hostId;
    return '${host}_$name';
  }

  Future<void> connect({
    required String host,
    int controlPort = HSBRemoteConstants.desktopDefaultControlPort,
    int streamPort = HSBRemoteConstants.desktopDefaultStreamPort,
    required String deviceName,
    String osName = 'desktop',
    String? hostId,
    String? qrPin,
    String? expectedFingerprint,
  }) async {
    await disconnect(notify: false);

    currentHost = host;
    currentDeviceName = deviceName;
    currentOsName = osName;
    currentControlPort = controlPort;
    currentStreamPort = streamPort;
    _activeHostId = hostId;
    _pendingPin = qrPin?.trim();
    _expectedFingerprint = expectedFingerprint?.trim().toLowerCase();
    isConnecting = true;
    notifyListeners();

    final key = _hostKey(hostId: hostId, host: host, name: deviceName);
    final saved = await _storage.loadDesktopCredential(key);
    _activeToken = saved?['token']?.toString();
    if ((_expectedFingerprint ?? '').isEmpty &&
        saved?['certSha256'] is String) {
      _expectedFingerprint = saved!['certSha256'] as String;
    }

    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8)
        ..badCertificateCallback = (cert, certHost, port) {
          final fp = sha256.convert(cert.der).toString().toLowerCase();
          final expected = _expectedFingerprint?.trim().toLowerCase() ?? '';
          if (expected.isNotEmpty) {
            final matches = fp.startsWith(expected) || expected.startsWith(fp);
            if (!matches) return false;
          }
          _expectedFingerprint = fp;
          return true;
        };

      final ws = await WebSocket.connect(
        'wss://$host:$controlPort/ws',
        customClient: client,
      );
      _controlSocket = ws;
      ws.listen(
        _handleControlMessage,
        onDone: () => _handleSocketClosed('连接已断开'),
        onError: (e) => _handleSocketClosed(e.toString()),
        cancelOnError: true,
      );

      final clientId = await _storage.getOrCreateClientUuid();
      final myName = await _bridge.getDeviceName();

      if (_activeToken != null && _activeToken!.isNotEmpty) {
        sendControlJson({
          'type': 'auth',
          'clientId': clientId,
          'deviceToken': _activeToken,
          'token': _activeToken,
          'deviceName': myName,
        });
      } else if (_pendingPin != null && _pendingPin!.isNotEmpty) {
        isPairing = true;
        sendControlJson({
          'type': 'pair',
          'clientId': clientId,
          'deviceName': myName,
          'pin': _pendingPin,
        });
      } else {
        isPairing = true;
        onPairingRequired?.call();
      }
      notifyListeners();
    } catch (e) {
      isConnecting = false;
      isPairing = false;
      isConnected = false;
      onError?.call('无法连接桌面宿主：$e');
      notifyListeners();
    }
  }

  Future<void> submitPin(String pin) async {
    final clean = pin.trim();
    if (clean.isEmpty) return;
    _pendingPin = clean;
    if (_controlSocket == null && currentHost != null) {
      await connect(
        host: currentHost!,
        controlPort: currentControlPort,
        streamPort: currentStreamPort,
        deviceName: currentDeviceName ?? '电脑桌面',
        osName: currentOsName,
        hostId: _activeHostId,
        qrPin: clean,
        expectedFingerprint: _expectedFingerprint,
      );
      return;
    }
    final clientId = await _storage.getOrCreateClientUuid();
    final myName = await _bridge.getDeviceName();
    sendControlJson({
      'type': 'pair',
      'clientId': clientId,
      'deviceName': myName,
      'pin': clean,
    });
  }

  Future<void> disconnect({bool notify = true}) async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await stopMonitor(notify: false);
    await _controlSocket?.close();
    _controlSocket = null;
    isConnected = false;
    isConnecting = false;
    isPairing = false;
    if (notify) notifyListeners();
  }

  void _handleSocketClosed(String reason) {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _controlSocket = null;
    isConnected = false;
    isConnecting = false;
    isPairing = false;
    isMonitoring = false;
    if (_disposed) return;
    onError?.call(reason);
    notifyListeners();
  }

  void _handleControlMessage(dynamic raw) {
    if (raw is! String) return;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return;
      final type = json['type']?.toString() ?? '';

      switch (type) {
        case 'pair.ok':
        case 'pair_ok':
        case 'auth.ok':
        case 'auth_ok':
          final token = (json['deviceToken'] ?? json['token'])?.toString();
          if (token != null && token.isNotEmpty) {
            _activeToken = token;
            final key = _hostKey(
              hostId: _activeHostId,
              host: currentHost ?? '',
              name: currentDeviceName ?? '',
            );
            _storage.saveDesktopCredential(key, {
              'token': token,
              'certSha256': _expectedFingerprint ?? '',
              'deviceName': currentDeviceName ?? '',
              'host': currentHost ?? '',
            });
          }
          isConnected = true;
          isConnecting = false;
          isPairing = false;
          _startHeartbeat();
          if (json['permissions'] is Map) {
            permissions = DesktopHostPermissions.fromMap(
              json['permissions'] as Map,
            );
          }
          if (json['telemetry'] is Map) {
            telemetry.updateFromMap(json['telemetry'] as Map);
          }
          if (json['llmConfig'] is Map) {
            final cfg = DesktopSyncedLlmConfig.fromJson(
              json['llmConfig'] as Map,
              hostName: json['hostName']?.toString() ?? currentDeviceName ?? '电脑桌面',
            );
            syncedLlmConfig = cfg;
            _storage.saveSyncedLlmConfig(cfg.toJson());
            onLlmConfigSynced?.call(cfg);
          } else {
            requestLlmConfigSync();
          }
          notifyListeners();
        case 'auth.required':
        case 'auth_required':
        case 'pair.required':
        case 'pair_required':
          final pin = _pendingPin?.trim() ?? '';
          if (pin.isNotEmpty) {
            _pendingPin = null;
            _activeToken = null;
            isConnecting = true;
            isPairing = true;
            unawaited(submitPin(pin));
            notifyListeners();
            return;
          }
          isConnecting = false;
          isPairing = true;
          onPairingRequired?.call();
          notifyListeners();
        case 'auth_failed':
        case 'auth.failed':
          isConnecting = false;
          isPairing = true;
          final reason = json['reason']?.toString() ?? '配对验证失败';
          onError?.call(reason);
          onPairingRequired?.call();
          notifyListeners();
        case 'telemetry':
          if (json['data'] is Map) {
            telemetry.updateFromMap(json['data'] as Map);
          } else {
            telemetry.updateFromMap(json);
          }
          notifyListeners();
        case 'permissions':
        case 'permissions_changed':
          final permMap = json['permissions'] ?? json['data'];
          if (permMap is Map) {
            permissions = DesktopHostPermissions.fromMap(permMap);
            notifyListeners();
          }
        case 'clipboard_data':
        case 'clipboard.data':
          latestClipboardText = json['text']?.toString() ?? '';
          Clipboard.setData(ClipboardData(text: latestClipboardText));
          lastActionNotice = '已读取电脑剪贴板并写入手机剪贴板';
          notifyListeners();
        case 'llm_config_sync':
        case 'llm.config':
          if (json['config'] is Map) {
            final cfg = DesktopSyncedLlmConfig.fromJson(
              json['config'] as Map,
              hostName: json['hostName']?.toString() ?? currentDeviceName ?? '电脑桌面',
            );
            syncedLlmConfig = cfg;
            _storage.saveSyncedLlmConfig(cfg.toJson());
            onLlmConfigSynced?.call(cfg);
            lastActionNotice = cfg.enabled
                ? '已同步 ${cfg.syncedFromHostName} 大模型配置（${cfg.model}）'
                : '电脑端已暂停大模型配置同步';
            notifyListeners();
          }
        case 'action_result':
          final msg = json['message']?.toString();
          if (msg != null && msg.isNotEmpty) {
            lastActionNotice = msg;
            if (json['ok'] == false) {
              onError?.call(msg);
            }
            notifyListeners();
          }
        case 'revoked':
          final key = _hostKey(
            hostId: _activeHostId,
            host: currentHost ?? '',
            name: currentDeviceName ?? '',
          );
          _storage.removeDesktopCredential(key);
          _handleSocketClosed('电脑端已移除当前手机授权，请重新扫码配对');
      }
    } catch (_) {}
  }

  void sendControlJson(Map<String, dynamic> map) {
    final ws = _controlSocket;
    if (ws == null) return;
    try {
      ws.add(jsonEncode(map));
    } catch (_) {}
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (isConnected) {
        sendControlJson({
          'type': 'ping',
          'ts': DateTime.now().millisecondsSinceEpoch,
        });
      }
    });
  }

  // MARK: - Outbound Remote / Trackpad / System Commands

  static (double, double) _acceleratePointerDelta(double dx, double dy) {
    final dist = (dx * dx + dy * dy);
    // 慢速微移 1.75x，快速滑屏顺滑加速到 ~3.8x，贴近 MacBook 原生触控板手感
    final gain = dist < 4.0
        ? 1.75
        : (dist < 64.0 ? 2.45 : (dist < 400.0 ? 3.1 : 3.8));
    return (dx * gain, dy * gain);
  }

  void sendCursorMove(double dx, double dy) {
    if (!isConnected) return;
    if (dx.abs() < 0.01 && dy.abs() < 0.01) return;
    final (adx, ady) = _acceleratePointerDelta(dx, dy);
    sendControlJson({
      'type': 'cursor.move',
      'dx': adx,
      'dy': ady,
    });
  }

  void sendMouseClick({String button = 'left', int count = 1}) {
    if (!isConnected) return;
    sendControlJson({'type': 'mouse.click', 'button': button, 'count': count});
  }

  void sendMouseDrag({
    required DragState state,
    required double dx,
    required double dy,
  }) {
    if (!isConnected) return;
    final (adx, ady) = state == DragState.changed
        ? _acceleratePointerDelta(dx, dy)
        : (dx, dy);
    sendControlJson({
      'type': 'mouse.drag',
      'state': state.value,
      'dx': adx,
      'dy': ady,
    });
  }

  void sendMouseScroll(double dx, double dy) {
    if (!isConnected) return;
    sendControlJson({'type': 'mouse.scroll', 'dx': dx, 'dy': dy});
  }

  void sendMouseZoom(double scale) {
    if (!isConnected) return;
    sendControlJson({'type': 'mouse.zoom', 'scale': scale});
  }

  void sendText(String text) {
    if (!isConnected || text.isEmpty) return;
    sendControlJson({'type': 'keyboard.text', 'text': text});
  }

  void sendKey(String key, {List<String> modifiers = const []}) {
    if (!isConnected || key.isEmpty) return;
    sendControlJson({
      'type': 'keyboard.key',
      'key': key,
      'modifiers': modifiers,
    });
  }

  void sendRemoteAction(String action) {
    if (!isConnected || action.isEmpty) return;
    sendControlJson({'type': 'remote.action', 'action': action});
  }

  void setVolume(double value) {
    if (!isConnected) return;
    telemetry.volume = value.clamp(0.0, 1.0);
    sendControlJson({'type': 'system.setVolume', 'value': telemetry.volume});
    notifyListeners();
  }

  void setMute(bool muted) {
    if (!isConnected) return;
    telemetry.muted = muted;
    sendControlJson({'type': 'system.setMute', 'muted': muted});
    notifyListeners();
  }

  void setBrightness(double value) {
    if (!isConnected) return;
    telemetry.brightness = value.clamp(0.05, 1.0);
    sendControlJson({
      'type': 'system.setBrightness',
      'value': telemetry.brightness,
    });
    notifyListeners();
  }

  void sendPowerAction(String action) {
    if (!isConnected) return;
    sendControlJson({'type': 'system.power', 'action': action});
  }

  void launchQuickApp(String appId) {
    if (!isConnected) return;
    sendControlJson({'type': 'system.launchApp', 'identifier': appId});
  }

  void requestClipboardFromHost() {
    if (!isConnected) return;
    sendControlJson({'type': 'system.clipboardGet'});
  }

  void pushClipboardToHost(String text) {
    if (!isConnected) return;
    sendControlJson({'type': 'system.clipboardSet', 'text': text});
  }

  void requestLlmConfigSync() {
    if (!isConnected) return;
    sendControlJson({'type': 'llm.getConfig'});
  }

  void sendMonitorTouch({
    required double normX,
    required double normY,
    String button = 'left',
    int count = 1,
  }) {
    if (!isConnected) return;
    sendControlJson({
      'type': 'monitor.tap',
      'displayId': selectedDisplayId,
      'xRatio': normX.clamp(0.0, 1.0),
      'yRatio': normY.clamp(0.0, 1.0),
      'button': button,
      'count': count,
    });
  }

  // MARK: - Screen Monitor Stream (TLS TCP + 20-byte 'HSBF' binary frame)

  Future<void> startMonitor() async {
    if (!isConnected || currentHost == null || _activeToken == null) return;
    await stopMonitor(notify: false);

    try {
      final socket = await SecureSocket.connect(
        currentHost!,
        currentStreamPort,
        timeout: const Duration(seconds: 6),
        onBadCertificate: (cert) {
          final fp = sha256.convert(cert.der).toString().toLowerCase();
          final expected = _expectedFingerprint?.trim().toLowerCase() ?? '';
          if (expected.isEmpty) return true;
          return fp.startsWith(expected) || expected.startsWith(fp);
        },
      );
      _streamSocket = socket;
      _streamBuffer.clear();
      _streamHandshakeDone = false;
      isMonitoring = true;
      _fpsCounter = 0;
      _fpsLastTick = DateTime.now();

      final clientId = await _storage.getOrCreateClientUuid();
      final handshake = jsonEncode({
        'clientId': clientId,
        'deviceToken': _activeToken,
      });
      socket.write('$handshake\n');

      socket.listen(
        _handleStreamBytes,
        onDone: () {
          isMonitoring = false;
          notifyListeners();
        },
        onError: (_) {
          isMonitoring = false;
          notifyListeners();
        },
      );

      // 同时通知 WebSocket 控制通道启动抓屏帧调度
      sendControlJson({
        'type': 'monitor.start',
        'displayId': selectedDisplayId,
        'width': selectedQualityPreset.maxWidth,
        'fps': selectedQualityPreset.fps,
        'quality': selectedQualityPreset.quality,
      });
      notifyListeners();
    } catch (e) {
      lastActionNotice = '屏幕监控连接失败：$e';
      isMonitoring = false;
      notifyListeners();
    }
  }

  Future<void> stopMonitor({bool notify = true}) async {
    final wasMonitoring = isMonitoring;
    isMonitoring = false;
    if (wasMonitoring && isConnected) {
      sendControlJson({'type': 'monitor.stop'});
    }
    final s = _streamSocket;
    _streamSocket = null;
    _streamBuffer.clear();
    _streamHandshakeDone = false;
    await s?.close();
    if (notify) notifyListeners();
  }

  void _handleStreamBytes(Uint8List chunk) {
    _streamBuffer.add(chunk);
    var data = _streamBuffer.takeBytes();

    if (!_streamHandshakeDone) {
      final nlIndex = data.indexOf(0x0A);
      if (nlIndex < 0) {
        _streamBuffer.add(data);
        return;
      }
      _streamHandshakeDone = true;
      data = Uint8List.fromList(data.sublist(nlIndex + 1));
    }

    var offset = 0;
    while (data.length - offset >= 20) {
      // Magic 'HSBF' = 0x48 0x53 0x42 0x46
      if (data[offset] != 0x48 ||
          data[offset + 1] != 0x53 ||
          data[offset + 2] != 0x42 ||
          data[offset + 3] != 0x46) {
        offset++;
        continue;
      }
      final bd = ByteData.sublistView(data, offset, offset + 20);
      final width = bd.getUint16(8, Endian.big);
      final height = bd.getUint16(10, Endian.big);
      final payloadLen = bd.getUint32(12, Endian.big);
      if (payloadLen > 8 * 1024 * 1024) {
        offset += 4;
        continue;
      }
      if (data.length - offset < 20 + payloadLen) break;

      currentMonitorFrame = Uint8List.fromList(
        data.sublist(offset + 20, offset + 20 + payloadLen),
      );
      currentMonitorResolution = '${width}x$height';
      _fpsCounter++;
      final now = DateTime.now();
      if (now.difference(_fpsLastTick).inMilliseconds >= 1000) {
        measuredMonitorFps = _fpsCounter;
        _fpsCounter = 0;
        _fpsLastTick = now;
      }
      offset += 20 + payloadLen;
      notifyListeners();
    }

    if (offset < data.length) {
      _streamBuffer.add(data.sublist(offset));
    }
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    disconnect(notify: false);
    super.dispose();
  }
}
