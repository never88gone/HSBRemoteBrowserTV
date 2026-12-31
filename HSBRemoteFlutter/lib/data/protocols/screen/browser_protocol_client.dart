import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../domain/models/remote_constants.dart';
import '../../services/json_message_parser.dart';
import '../../services/platform_bridge.dart';
import '../../services/reconnection_policy.dart';
import '../../services/storage_service.dart';
import 'screen_commands.dart';

/// 糖葫芦大屏浏览器 (`_thltv._tcp:56789`) 专有 TLS 1.2 PSK + JSON 流协议客户端
/// 完整对齐 tvOS `HSBTVOSPairingCoordinator.m` 与 Android TV `PairingManager.kt`：
/// - 首次扫码配对：`hsbremote://pair?tv=<id>&name=<n>&host=<h>&port=<p>&token=<b64url>&expires=<ts>&platform=<tvos|android>`
///   使用 `identity = "pairing"` + `psk = decodeBase64Url(token)` 建连，发送 `remote_hello` 交换长期 `deviceKey`；
/// - 后续重连：使用 `identity = deviceID` + `psk = decodeBase64Url(deviceKey)` 建连并发送 `remote_hello` 等待 `remote_hello_ack`；
/// - 也兼容直接提供 64 位 hex `key` + `id` 的直连配对链接（用于自动化联调测试）。
class HSBBrowserProtocolClient extends ChangeNotifier {
  HSBBrowserProtocolClient({
    PlatformBridge? bridge,
    StorageService? storage,
  }) : _bridge = bridge ?? PlatformBridge.instance,
       _storage = storage ?? StorageService();

  final PlatformBridge _bridge;
  final StorageService _storage;
  final HSBJsonMessageParser _parser = HSBJsonMessageParser();
  final HSBReconnectionPolicy _reconnectPolicy = HSBReconnectionPolicy();

  StreamSubscription<Map<dynamic, dynamic>>? _socketSub;
  Timer? _heartbeatTimer;
  Timer? _pongWatchdogTimer;
  DateTime _lastInboundAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _idleTimeout = Duration(seconds: 26);
  static const Duration _pongTimeout = Duration(seconds: 3);

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  bool _isReconnecting = false;
  bool get isReconnecting => _isReconnecting;

  String _connectedHost = '';
  String get connectedHost => _connectedHost;

  int _connectedPort = HSBRemoteConstants.screenDefaultPort;
  int get connectedPort => _connectedPort;

  String _deviceName = '';
  String get deviceName => _deviceName;

  String _tvId = '';
  String get tvId => _tvId;

  String _platform = '';
  String get platform => _platform;

  String _pairingIdentity = '';
  Uint8List? _pairingKey;

  // 握手期间临时字段
  String _pendingDeviceId = '';
  String _pendingDeviceKeyB64Url = '';
  Uint8List? _pendingDeviceKeyBytes;
  String _pendingPairingToken = '';

  final StreamController<Map<String, dynamic>> _inboundController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get inboundMessages => _inboundController.stream;

  void _ensureListening() {
    _socketSub ??= _bridge.pskSocketEvents.listen(_handlePlatformSocketEvent);
  }

  Future<bool> restoreSavedConnectionIfAvailable() async {
    final saved = await _storage.loadBrowserPairingRecord();
    if (saved == null) return false;
    final host = (saved['host'] ?? '').toString();
    final port =
        (saved['port'] as num?)?.toInt() ?? HSBRemoteConstants.screenDefaultPort;
    final identity = (saved['identity'] ?? saved['deviceID'] ?? '').toString();
    final keyStr = (saved['keyHex'] ?? '').toString();
    final keyB64 = (saved['deviceKey'] ?? '').toString();
    final name = (saved['deviceName'] ?? saved['name'] ?? '糖葫芦大屏').toString();
    _tvId = (saved['tvID'] ?? '').toString();
    _platform = (saved['platform'] ?? '').toString();

    Uint8List keyBytes = Uint8List(0);
    if (keyB64.isNotEmpty) {
      keyBytes = decodeBase64Url32(keyB64) ?? Uint8List(0);
      _pendingDeviceKeyB64Url = keyB64;
    } else if (keyStr.length == 64) {
      keyBytes = _hexToBytes(keyStr);
      _pendingDeviceKeyB64Url = encodeBase64Url(keyBytes);
    }

    if (host.isEmpty || identity.isEmpty || keyBytes.length != 32) {
      return false;
    }
    _pendingDeviceId = identity;
    _pendingDeviceKeyBytes = keyBytes;
    _pendingPairingToken = '';

    return connectWithPsk(
      host: host,
      port: port,
      identity: identity,
      pskKey: keyBytes,
      deviceName: name,
    );
  }

  Future<bool> connectFromPairingUrl(Uri uri) async {
    final q = uri.queryParameters;
    final host = (q['host'] ?? q['ip'] ?? '').trim();
    final port =
        int.tryParse(q['port'] ?? '') ?? HSBRemoteConstants.screenDefaultPort;
    final name = (q['name'] ?? '糖葫芦浏览器').trim();
    final token = (q['token'] ?? '').trim();

    if (host.isEmpty || port < 1024 || port > 65535) return false;

    // 1. 标准 TV 端扫码协议：带 32 字节 Base64URL token
    if (token.isNotEmpty) {
      final tokenBytes = decodeBase64Url32(token);
      if (tokenBytes == null) return false;

      final deviceId = await _storage.getOrCreateClientUuid();
      final rnd = Random.secure();
      final newKeyBytes = Uint8List.fromList(
        List<int>.generate(32, (_) => rnd.nextInt(256)),
      );
      final newKeyB64 = encodeBase64Url(newKeyBytes);

      _tvId = (q['tv'] ?? '').trim();
      _platform = (q['platform'] ?? '').trim().toLowerCase();
      _pendingDeviceId = deviceId;
      _pendingDeviceKeyB64Url = newKeyB64;
      _pendingDeviceKeyBytes = newKeyBytes;
      _pendingPairingToken = token;

      return connectWithPsk(
        host: host,
        port: port,
        identity: 'pairing',
        pskKey: tokenBytes,
        deviceName: name,
      );
    }

    // 2. 直连 PSK 模式（id + 64 位 hex key 或 Base64URL key）
    final identity = (q['id'] ?? q['identity'] ?? '').trim();
    final rawKey = (q['key'] ?? q['psk'] ?? '').trim();
    Uint8List? keyBytes;
    if (rawKey.replaceAll('-', '').length == 64 &&
        RegExp(r'^[0-9a-fA-F-]+$').hasMatch(rawKey)) {
      keyBytes = _hexToBytes(rawKey);
    } else {
      keyBytes = decodeBase64Url32(rawKey);
    }
    if (identity.isEmpty || keyBytes == null || keyBytes.length != 32) {
      return false;
    }

    _tvId = (q['tv'] ?? '').trim();
    _platform = (q['platform'] ?? '').trim().toLowerCase();
    _pendingDeviceId = identity;
    _pendingDeviceKeyBytes = keyBytes;
    _pendingDeviceKeyB64Url = encodeBase64Url(keyBytes);
    _pendingPairingToken = '';

    await _storage.saveBrowserPairingRecord({
      'tvID': _tvId,
      'host': host,
      'port': port,
      'identity': identity,
      'deviceID': identity,
      'deviceKey': _pendingDeviceKeyB64Url,
      'keyHex': _bytesToHex(keyBytes),
      'deviceName': name,
      'platform': _platform,
    });

    return connectWithPsk(
      host: host,
      port: port,
      identity: identity,
      pskKey: keyBytes,
      deviceName: name,
    );
  }

  bool _manualDisconnect = false;

  Future<bool> connectWithPsk({
    required String host,
    int port = HSBRemoteConstants.screenDefaultPort,
    required String identity,
    required Uint8List pskKey,
    String deviceName = '糖葫芦浏览器',
  }) async {
    _ensureListening();
    _manualDisconnect = false;
    _connectedHost = host;
    _connectedPort = port;
    _pairingIdentity = identity;
    _pairingKey = pskKey;
    _deviceName = deviceName;
    _isReconnecting = false;
    _parser.reset();
    notifyListeners();

    return _bridge.connectPskSocket(
      host: host,
      port: port,
      identity: identity,
      pskKey: pskKey,
    );
  }

  Future<void> disconnect({bool userInitiated = true}) async {
    if (userInitiated) {
      _manualDisconnect = true;
      _reconnectPolicy.markManualDisconnect();
    }
    _stopHeartbeat();
    _isConnected = false;
    _isReconnecting = false;
    _parser.reset();
    await _bridge.disconnectPskSocket();
    notifyListeners();
  }

  Future<void> forgetPairingAndDisconnect() async {
    await _storage.clearBrowserPairingRecord();
    _pairingKey = null;
    _pairingIdentity = '';
    _deviceName = '';
    _pendingPairingToken = '';
    await disconnect(userInitiated: true);
  }

  Future<void> refreshConnection() async {
    if (_connectedHost.isEmpty || _pairingKey == null) {
      await restoreSavedConnectionIfAvailable();
      return;
    }
    await connectWithPsk(
      host: _connectedHost,
      port: _connectedPort,
      identity: _pairingIdentity,
      pskKey: _pairingKey!,
      deviceName: _deviceName,
    );
  }

  /// App 回到前台时调用：若当前标记已连接，发送 ping 并在 3s 内等待 pong；
  /// 若超时未响应或已断开，立即自动触发重连。
  Future<void> verifyOrReconnect() async {
    if (_manualDisconnect) return;
    if (!_isConnected) {
      if (_connectedHost.isNotEmpty && _pairingKey != null && _pairingIdentity != 'pairing') {
        await refreshConnection();
      } else {
        await restoreSavedConnectionIfAvailable();
      }
      return;
    }
    _sendPingAndArmWatchdog();
  }

  bool send(HSBScreenCommand command) {
    return sendPayload(command.toMap());
  }

  bool sendPayload(Map<String, dynamic> payload) {
    if (!_isConnected) return false;
    final bytes = Uint8List.fromList(utf8.encode('${jsonEncode(payload)}\n'));
    _bridge.sendPskData(bytes);
    return true;
  }

  Future<void> _sendRemoteHello() async {
    final myName = await _bridge.getDeviceName();
    final hello = <String, dynamic>{
      'action': 'remote_hello',
      'deviceID': _pendingDeviceId.isNotEmpty
          ? _pendingDeviceId
          : _pairingIdentity,
      'deviceName': myName,
      'deviceKey': _pendingDeviceKeyB64Url,
      'protocolVersion': 1,
      'capabilities': const ['remote-control', 'iptv', 'epg', 'playback'],
      if (_pendingPairingToken.isNotEmpty) 'pairingToken': _pendingPairingToken,
    };
    final bytes = Uint8List.fromList(utf8.encode('${jsonEncode(hello)}\n'));
    await _bridge.sendPskData(bytes);
  }

  void _handlePlatformSocketEvent(Map<dynamic, dynamic> event) {
    final type = event['type']?.toString();
    debugPrint('[HSB_SCREEN] event=$type msg=${event['message'] ?? ''}');
    switch (type) {
      case 'ready':
        _isConnected = true;
        _isReconnecting = false;
        _lastInboundAt = DateTime.now();
        _reconnectPolicy.notifyConnected();
        _sendRemoteHello();
        _startHeartbeat();
        notifyListeners();
      case 'data':
        _lastInboundAt = DateTime.now();
        _cancelPongWatchdog();
        final raw = event['bytes'];
        if (raw is Uint8List) {
          final frames = _parser.append(raw);
          for (final frame in frames) {
            try {
              final decoded = jsonDecode(utf8.decode(frame));
              final map = decoded is Map<String, dynamic>
                  ? decoded
                  : (decoded is Map
                        ? decoded.map((k, v) => MapEntry(k.toString(), v))
                        : null);
              if (map != null) {
                _handleHandshakeOrInbound(map);
              }
            } catch (_) {}
          }
        }
      case 'closed':
      case 'error':
        _stopHeartbeat();
        final wasConnected = _isConnected;
        _isConnected = false;
        notifyListeners();
        if (!_manualDisconnect && (wasConnected || _pairingKey != null)) {
          _scheduleReconnect();
        }
      case 'log':
        debugPrint('[HSB_PSK_NATIVE] ${event['message'] ?? ''}');
    }
  }

  Future<void> _handleHandshakeOrInbound(Map<String, dynamic> map) async {
    final action = map['action']?.toString() ?? '';
    if (action == 'pong') {
      _lastInboundAt = DateTime.now();
      _cancelPongWatchdog();
      return;
    }
    if (action == 'remote_pairing_complete') {
      final serverTvId = map['tvID']?.toString() ?? _tvId;
      final serverPlatform = (map['platform']?.toString() ?? _platform)
          .toLowerCase();
      _tvId = serverTvId;
      _platform = serverPlatform;
      _pairingIdentity = _pendingDeviceId;
      _pairingKey = _pendingDeviceKeyBytes;
      _pendingPairingToken = '';
      if (_pendingDeviceKeyBytes != null) {
        await _storage.saveBrowserPairingRecord({
          'tvID': _tvId,
          'host': _connectedHost,
          'port': _connectedPort,
          'identity': _pairingIdentity,
          'deviceID': _pairingIdentity,
          'deviceKey': _pendingDeviceKeyB64Url,
          'keyHex': _bytesToHex(_pendingDeviceKeyBytes!),
          'deviceName': _deviceName,
          'platform': _platform,
        });
      }
      notifyListeners();
      return;
    }
    if (action == 'remote_hello_ack') {
      _tvId = map['tvID']?.toString() ?? _tvId;
      _platform = (map['platform']?.toString() ?? _platform).toLowerCase();
      notifyListeners();
      return;
    }
    _inboundController.add(map);
  }

  void _scheduleReconnect() {
    if (_connectedHost.isEmpty || _pairingKey == null) return;
    // 一次性 pairing token 不可重复用于自动重连
    if (_pairingIdentity == 'pairing') return;
    final scheduled = _reconnectPolicy.scheduleReconnectIfEligible((_, _) {
      if (_connectedHost.isEmpty || _pairingKey == null) return;
      _isReconnecting = true;
      notifyListeners();
      _bridge.connectPskSocket(
        host: _connectedHost,
        port: _connectedPort,
        identity: _pairingIdentity,
        pskKey: _pairingKey!,
      );
    });
    if (!scheduled) {
      _isReconnecting = false;
      notifyListeners();
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!_isConnected) return;
      final idle = DateTime.now().difference(_lastInboundAt);
      if (idle > _idleTimeout && _pairingIdentity != 'pairing') {
        debugPrint('[HSB_SCREEN] Heartbeat idle timeout (${idle.inSeconds}s), reconnecting...');
        _triggerStaleReconnect();
        return;
      }
      _sendPing();
    });
  }

  void _sendPing() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    sendPayload({'action': 'ping', 'timestamp': ts, 'ts': ts});
  }

  void _sendPingAndArmWatchdog() {
    if (!_isConnected) return;
    _sendPing();
    _pongWatchdogTimer?.cancel();
    _pongWatchdogTimer = Timer(_pongTimeout, () {
      if (_isConnected && !_manualDisconnect && _pairingIdentity != 'pairing') {
        debugPrint('[HSB_SCREEN] Pong watchdog timeout, reconnecting...');
        _triggerStaleReconnect();
      }
    });
  }

  void _cancelPongWatchdog() {
    _pongWatchdogTimer?.cancel();
    _pongWatchdogTimer = null;
  }

  Future<void> _triggerStaleReconnect() async {
    _stopHeartbeat();
    _isConnected = false;
    await _bridge.disconnectPskSocket();
    notifyListeners();
    if (!_manualDisconnect) {
      _scheduleReconnect();
    }
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _cancelPongWatchdog();
  }

  static String encodeBase64Url(Uint8List bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static Uint8List? decodeBase64Url32(String str) {
    final clean = str.trim();
    if (clean.isEmpty || clean.contains('=')) return null;
    try {
      final padded = clean.padRight((clean.length + 3) ~/ 4 * 4, '=');
      final bytes = base64Url.decode(padded);
      return bytes.length == 32 ? bytes : null;
    } catch (_) {
      return null;
    }
  }

  static Uint8List _hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (clean.length.isOdd) return Uint8List(0);
    final out = Uint8List(clean.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static String _bytesToHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  @override
  void dispose() {
    _stopHeartbeat();
    _reconnectPolicy.dispose();
    _socketSub?.cancel();
    _inboundController.close();
    super.dispose();
  }
}
