import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../bridge/desktop_native_bridge.dart';
import '../models/desktop_models.dart';
import '../security/tls_identity_manager.dart';
import '../storage/host_storage.dart';

class _ClientSession {
  final String clientId;
  final String deviceName;
  final String remoteAddress;
  final String localAddress;
  final WebSocket socket;
  final DateTime connectedAt = DateTime.now();
  MonitorSubscription? monitorSub;

  _ClientSession({
    required this.clientId,
    required this.deviceName,
    required this.remoteAddress,
    required this.localAddress,
    required this.socket,
  });
}

class _StreamClient {
  final String clientId;
  final SecureSocket socket;
  bool isClosing = false;

  _StreamClient({required this.clientId, required this.socket});
}

/// TLS 双通道桌面宿主核心服务：
/// 1. 控制与遥测通道：TLS WebSocket (默认端口 56890..56899)
/// 2. 屏幕监控二进制流通道：TLS TCP Frame Stream (默认端口 56891..56905)
class DesktopHostServer {
  final HostStorage storage;
  final DesktopNativeBridge nativeBridge;
  final String osName;
  final String archName;
  final String hostName;

  final String Function() pinProvider;
  final String Function(String remoteIp)? hostIpResolver;
  final Future<void> Function(TrustedMobileDevice device) onDevicePaired;
  final void Function(String category, String message, {bool isWarning}) onAuditLog;
  final void Function() onConnectionsChanged;

  HttpServer? _controlServer;
  SecureServerSocket? _streamServer;
  int controlPort = 56890;
  int streamPort = 56891;

  final Map<String, _ClientSession> _sessions = {};
  final List<_StreamClient> _streamClients = [];

  Timer? _telemetryTimer;
  Timer? _monitorTimer;
  bool _captureInFlight = false;
  int _frameSeq = 0;
  int _currentMonitorFps = 0;

  int _failedPinAttempts = 0;
  DateTime _pinLockUntil = DateTime.fromMillisecondsSinceEpoch(0);
  double _lastVolumeCached = 0.5;
  bool _lastMutedCached = false;

  DesktopHostServer({
    required this.storage,
    required this.nativeBridge,
    required this.osName,
    required this.archName,
    required this.hostName,
    required this.pinProvider,
    this.hostIpResolver,
    required this.onDevicePaired,
    required this.onAuditLog,
    required this.onConnectionsChanged,
  });

  List<ConnectedClientInfo> get connectedClients => _sessions.values
      .map((s) => ConnectedClientInfo(
            clientId: s.clientId,
            deviceName: s.deviceName,
            remoteAddress: s.remoteAddress,
            isMonitoring: s.monitorSub != null,
            connectedAt: s.connectedAt,
          ))
      .toList();

  bool get isAnyClientMonitoring => _sessions.values.any((s) => s.monitorSub != null);

  Future<void> start(TlsIdentityBundle tlsIdentity) async {
    await stop();

    controlPort = await _bindControlServer(tlsIdentity.securityContext);
    streamPort = await _bindStreamServer(tlsIdentity.securityContext, avoidPort: controlPort);

    _telemetryTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tickTelemetry());
    onAuditLog('server', 'TLS 双通道已就绪 (控制:$controlPort, 监控:$streamPort)');
  }

  Future<void> stop() async {
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _stopMonitorTimer();

    for (final s in _sessions.values.toList()) {
      await s.socket.close();
    }
    _sessions.clear();

    for (final sc in _streamClients.toList()) {
      sc.isClosing = true;
      await sc.socket.close();
    }
    _streamClients.clear();

    await _controlServer?.close(force: true);
    _controlServer = null;
    await _streamServer?.close();
    _streamServer = null;
  }

  Future<int> _bindControlServer(SecurityContext ctx) async {
    for (var port = 56890; port <= 56899; port++) {
      try {
        final server = await HttpServer.bindSecure(
          InternetAddress.anyIPv4,
          port,
          ctx,
          shared: false,
        );
        _controlServer = server;
        server.listen(_handleHttpRequest, onError: (e) {
          onAuditLog('server', '控制通道异常: $e', isWarning: true);
        });
        return port;
      } catch (_) {}
    }
    throw StateError('无法在 56890~56899 绑定控制端口');
  }

  Future<int> _bindStreamServer(SecurityContext ctx, {required int avoidPort}) async {
    for (var port = 56891; port <= 56910; port++) {
      if (port == avoidPort) continue;
      try {
        final server = await SecureServerSocket.bind(
          InternetAddress.anyIPv4,
          port,
          ctx,
        );
        _streamServer = server;
        server.listen(_handleStreamSocket, onError: (e) {
          onAuditLog('stream', '监控通道异常: $e', isWarning: true);
        });
        return port;
      } catch (_) {}
    }
    throw StateError('无法在 56891~56910 绑定监控流端口');
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    final remoteIP = request.connectionInfo?.remoteAddress.address ?? 'unknown';
    final localIP = hostIpResolver?.call(remoteIP) ?? '';
    if (request.uri.path == '/health') {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({
        'status': 'ok',
        'app': 'Tanghulu Smart Remote',
        'bundleId': 'com.never88gone.thlbrowserios',
        'hostId': storage.hostId,
        'hostName': hostName,
        'os': osName,
        'streamPort': streamPort,
      }));
      await request.response.close();
      return;
    }

    if (WebSocketTransformer.isUpgradeRequest(request)) {
      final ws = await WebSocketTransformer.upgrade(request);
      _attachControlWebSocket(ws, remoteIP, localIP);
      return;
    }

    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  void _attachControlWebSocket(WebSocket ws, String remoteIP, String localIP) {
    _ClientSession? session;
    final authTimeout = Timer(const Duration(seconds: 180), () {
      if (session == null) {
        ws.close(WebSocketStatus.policyViolation, 'Auth timeout');
      }
    });

    ws.listen(
      (rawData) async {
        if (rawData is! String) return;
        Map<String, dynamic> msg;
        try {
          msg = jsonDecode(rawData) as Map<String, dynamic>;
        } catch (_) {
          return;
        }

        final type = msg['type'] as String? ?? '';
        if (session == null) {
          final authed = await _handleAuthHandshake(ws, remoteIP, localIP, type, msg);
          if (authed != null) {
            authTimeout.cancel();
            session = authed;
          }
          return;
        }

        await _handleAuthenticatedMessage(session!, type, msg);
      },
      onDone: () {
        authTimeout.cancel();
        if (session != null) {
          final removed = _sessions.remove(session!.clientId);
          if (removed != null) {
            _recomputeMonitorSchedule();
            onConnectionsChanged();
            onAuditLog('disconnect', '${removed.deviceName} ($remoteIP) 已断开');
          }
        }
      },
      onError: (_) {
        authTimeout.cancel();
      },
    );
  }

  Future<_ClientSession?> _handleAuthHandshake(
    WebSocket ws,
    String remoteIP,
    String localIP,
    String type,
    Map<String, dynamic> msg,
  ) async {
    final clientId = (msg['clientId'] as String? ?? '').trim();
    final deviceName = (msg['deviceName'] as String? ?? 'iPhone').trim();
    if (clientId.isEmpty) {
      _sendJson(ws, {'type': 'auth_failed', 'reason': '缺少客户端标识'});
      return null;
    }

    if (type == 'hello') {
      _sendJson(ws, {'type': 'auth_required', 'reason': 'hello'});
      return null;
    }

    if (type == 'auth') {
      final token = msg['deviceToken'] as String? ?? '';
      final tokenHash = HostStorage.hashToken(token);
      final idx = storage.trustedDevices.indexWhere((d) => d.clientId == clientId && d.tokenHash == tokenHash);
      if (idx >= 0) {
        storage.trustedDevices[idx] = storage.trustedDevices[idx].copyWith(
          deviceName: deviceName,
          lastSeenAt: DateTime.now(),
        );
        await storage.save();
        final s = _registerSession(clientId, deviceName, remoteIP, localIP, ws);
        await _sendAuthSuccess(ws, localIP: localIP, issuedToken: null);
        onAuditLog('connect', '$deviceName ($remoteIP) 凭据免密连入');
        return s;
      }
      _sendJson(ws, {'type': 'auth_required', 'reason': 'token_invalid'});
      onAuditLog('auth', '$deviceName ($remoteIP) 凭证失效，等待重新配对', isWarning: true);
      return null;
    }

    if (type == 'pair') {
      final now = DateTime.now();
      if (now.isBefore(_pinLockUntil)) {
        final left = _pinLockUntil.difference(now).inSeconds + 1;
        _sendJson(ws, {'type': 'auth_failed', 'reason': '错误次数过多，请 ${left}s 后重试'});
        return null;
      }

      final pin = (msg['pin'] as String? ?? '').trim();
      final expectedPin = pinProvider().trim();
      if (pin.isEmpty || pin != expectedPin) {
        _failedPinAttempts++;
        if (_failedPinAttempts >= 5) {
          _pinLockUntil = now.add(const Duration(seconds: 30));
          _failedPinAttempts = 0;
        }
        _sendJson(ws, {'type': 'auth_failed', 'reason': '配对码校验失败，请核对电脑端显示的 6 位配对码'});
        onAuditLog('pair', '$deviceName ($remoteIP) 输入错误配对码', isWarning: true);
        return null;
      }

      _failedPinAttempts = 0;
      final newToken = HostStorage.generateSecureToken();
      final record = TrustedMobileDevice(
        clientId: clientId,
        deviceName: deviceName,
        tokenHash: HostStorage.hashToken(newToken),
        pairedAt: now,
        lastSeenAt: now,
      );
      await onDevicePaired(record);

      final s = _registerSession(clientId, deviceName, remoteIP, localIP, ws);
      await _sendAuthSuccess(ws, localIP: localIP, issuedToken: newToken);
      onAuditLog('pair', '$deviceName ($remoteIP) 完成安全配对并建立长连接');
      return s;
    }

    return null;
  }

  _ClientSession _registerSession(String clientId, String deviceName, String remoteIP, String localIP, WebSocket ws) {
    final old = _sessions.remove(clientId);
    if (old != null && old.socket != ws) {
      old.socket.close();
    }
    final session = _ClientSession(
      clientId: clientId,
      deviceName: deviceName,
      remoteAddress: remoteIP,
      localAddress: localIP,
      socket: ws,
    );
    _sessions[clientId] = session;
    onConnectionsChanged();
    return session;
  }

  Future<void> _sendAuthSuccess(WebSocket ws, {required String localIP, String? issuedToken}) async {
    final telemetry = await nativeBridge.getTelemetry();
    _sendJson(ws, {
      'type': 'auth_ok',
      'deviceToken': ?issuedToken,
      'hostInfo': {
        'hostId': storage.hostId,
        'hostName': hostName,
        'os': osName,
        'arch': archName,
        'controlPort': controlPort,
        'streamPort': streamPort,
      },
      'permissions': storage.permissions.toJson(),
      'telemetry': telemetry,
      if (storage.llmConfig.enabled && storage.llmConfig.isConfigured)
        'llmConfig': storage.llmConfig.toSyncJsonForRemote(localIP),
    });
  }

  void broadcastLlmConfig() {
    for (final s in _sessions.values) {
      _sendJson(s.socket, {
        'type': 'llm_config_sync',
        'hostName': hostName,
        'config': storage.llmConfig.toSyncJsonForRemote(s.localAddress),
      });
    }
  }

  void broadcastPermissions() {
    for (final s in _sessions.values) {
      _sendJson(s.socket, {
        'type': 'permissions_changed',
        'permissions': storage.permissions.toJson(),
      });
    }
    if (storage.permissions.privacyPaused || !storage.permissions.allowMonitor) {
      for (final s in _sessions.values) {
        s.monitorSub = null;
      }
      _recomputeMonitorSchedule();
      onConnectionsChanged();
    }
  }

  Future<void> revokeClient(String clientId) async {
    final s = _sessions.remove(clientId);
    if (s != null) {
      _sendJson(s.socket, {'type': 'revoked'});
      await s.socket.close();
    }
    for (final sc in _streamClients.where((c) => c.clientId == clientId).toList()) {
      sc.isClosing = true;
      await sc.socket.close();
      _streamClients.remove(sc);
    }
    _recomputeMonitorSchedule();
    onConnectionsChanged();
  }

  Future<void> _handleAuthenticatedMessage(_ClientSession s, String type, Map<String, dynamic> msg) async {
    if (type == 'ping') {
      _sendJson(s.socket, {'type': 'pong', 'ts': msg['ts'] ?? DateTime.now().millisecondsSinceEpoch});
      return;
    }

    if (storage.permissions.privacyPaused &&
        type != 'system.clipboardGet' &&
        type != 'monitor.stop') {
      _sendJson(s.socket, {
        'type': 'action_result',
        'ok': false,
        'message': '电脑端当前已启用“隐私暂停”，所有遥控与监控已挂起',
      });
      return;
    }

    switch (type) {
      case 'cursor.move':
        final dx = (msg['dx'] as num?)?.toDouble() ?? 0.0;
        final dy = (msg['dy'] as num?)?.toDouble() ?? 0.0;
        await nativeBridge.moveCursor(dx, dy);
        break;

      case 'mouse.click':
        final btn = msg['button'] as String? ?? 'left';
        final cnt = (msg['count'] as num?)?.toInt() ?? 1;
        await nativeBridge.mouseClick(btn, count: cnt);
        break;

      case 'mouse.drag':
        final st = msg['state'] as String? ?? 'changed';
        final dx = (msg['dx'] as num?)?.toDouble() ?? 0.0;
        final dy = (msg['dy'] as num?)?.toDouble() ?? 0.0;
        await nativeBridge.mouseDrag(st, dx, dy);
        break;

      case 'mouse.scroll':
        final dx = (msg['dx'] as num?)?.toDouble() ?? 0.0;
        final dy = (msg['dy'] as num?)?.toDouble() ?? 0.0;
        await nativeBridge.mouseScroll(dx, dy);
        break;

      case 'mouse.zoom':
        final scale = (msg['scale'] as num?)?.toDouble() ?? 1.0;
        await nativeBridge.mouseZoom(scale);
        break;

      case 'keyboard.text':
        final text = msg['text'] as String? ?? '';
        if (text.isNotEmpty) {
          await nativeBridge.inputText(text);
        }
        break;

      case 'keyboard.key':
        final key = msg['key'] as String? ?? '';
        final mods = (msg['modifiers'] as List?)?.whereType<String>().toList() ?? const [];
        if (key.isNotEmpty) {
          await nativeBridge.sendKey(key, modifiers: mods);
        }
        break;

      case 'remote.action':
        final action = msg['action'] as String? ?? '';
        await _executeRemoteMacro(action);
        break;

      case 'system.setVolume':
        final val = (msg['value'] as num?)?.toDouble() ?? 0.5;
        _lastVolumeCached = val;
        await nativeBridge.setVolume(val);
        break;

      case 'system.setMute':
        final muted = msg['muted'] as bool? ?? false;
        _lastMutedCached = muted;
        await nativeBridge.setMute(muted);
        break;

      case 'system.setBrightness':
        final val = (msg['value'] as num?)?.toDouble() ?? 0.7;
        await nativeBridge.setBrightness(val);
        break;

      case 'system.power':
        final action = msg['action'] as String? ?? '';
        final isDangerous = action == 'sleep' || action == 'reboot' || action == 'shutdown';
        if (isDangerous && !storage.permissions.allowPowerDangerous) {
          onAuditLog('power', '${s.deviceName} 尝试执行 $action 被拒绝 (未授权高危电源操作)', isWarning: true);
          _sendJson(s.socket, {
            'type': 'action_result',
            'ok': false,
            'message': '电脑端尚未开启“允许关机/重启/睡眠”，请在电脑端开关中放行',
          });
          return;
        }
        onAuditLog('power', '${s.deviceName} 执行电源控制: $action', isWarning: isDangerous);
        final ok = await nativeBridge.executePower(action);
        _sendJson(s.socket, {
          'type': 'action_result',
          'ok': ok,
          'message': ok ? '已下发 $action' : '执行 $action 失败，请检查系统权限',
        });
        break;

      case 'system.clipboardGet':
        final text = await nativeBridge.getClipboard();
        _sendJson(s.socket, {'type': 'clipboard_data', 'text': text});
        onAuditLog('clipboard', '${s.deviceName} 读取了电脑剪贴板 (${text.length} 字符)');
        break;

      case 'system.clipboardSet':
        final text = msg['text'] as String? ?? '';
        await nativeBridge.setClipboard(text);
        _sendJson(s.socket, {'type': 'action_result', 'ok': true, 'message': '已写入电脑剪贴板'});
        onAuditLog('clipboard', '${s.deviceName} 发送文本到电脑剪贴板 (${text.length} 字符)');
        break;

      case 'system.launchApp':
        final id = msg['identifier'] as String? ?? '';
        if (id.isNotEmpty) {
          final ok = await nativeBridge.launchApp(id);
          onAuditLog('app', '${s.deviceName} 切换/启动应用: $id -> ${ok ? "成功" : "失败"}', isWarning: !ok);
          _sendJson(s.socket, {
            'type': 'action_result',
            'ok': ok,
            'message': ok ? '已打开 $id' : '未能打开 $id',
          });
        }
        break;

      case 'llm.getConfig':
        _sendJson(s.socket, {
          'type': 'llm_config_sync',
          'hostName': hostName,
          'config': storage.llmConfig.toSyncJsonForRemote(s.localAddress),
        });
        break;

      case 'monitor.start':
        if (!storage.permissions.allowMonitor) {
          _sendJson(s.socket, {
            'type': 'action_result',
            'ok': false,
            'message': '电脑端当前关闭了“允许屏幕监控”',
          });
          return;
        }
        s.monitorSub = MonitorSubscription(
          displayId: (msg['displayId'] as num?)?.toInt() ?? 0,
          maxWidth: ((msg['width'] as num?)?.toInt() ?? 1280).clamp(480, 1920),
          fps: ((msg['fps'] as num?)?.toInt() ?? 15).clamp(2, 30),
          quality: ((msg['quality'] as num?)?.toInt() ?? 65).clamp(30, 90),
        );
        _recomputeMonitorSchedule();
        onConnectionsChanged();
        onAuditLog('monitor', '${s.deviceName} 开启屏幕监控 (${s.monitorSub!.maxWidth}p @ ${s.monitorSub!.fps}FPS)');
        break;

      case 'monitor.stop':
        if (s.monitorSub != null) {
          s.monitorSub = null;
          _recomputeMonitorSchedule();
          onConnectionsChanged();
          onAuditLog('monitor', '${s.deviceName} 停止屏幕监控');
        }
        break;

      case 'monitor.tap':
        if (!storage.permissions.allowMonitorTouch) {
          _sendJson(s.socket, {
            'type': 'action_result',
            'ok': false,
            'message': '安全策略：电脑端默认仅允许查看画面，开启“允许监控画面直接点击”后可点击',
          });
          return;
        }
        final displayId = (msg['displayId'] as num?)?.toInt() ?? 0;
        final xr = (msg['xRatio'] as num?)?.toDouble() ?? 0.5;
        final yr = (msg['yRatio'] as num?)?.toDouble() ?? 0.5;
        final btn = msg['button'] as String? ?? 'left';
        final cnt = (msg['count'] as num?)?.toInt() ?? 1;
        await nativeBridge.tapScreenRatio(
          displayId: displayId,
          xRatio: xr,
          yRatio: yr,
          button: btn,
          count: cnt,
        );
        break;
    }
  }

  Future<void> _executeRemoteMacro(String action) async {
    final isMac = osName == 'macos';
    switch (action) {
      case 'play_pause':
        await nativeBridge.sendKey('mediaPlayPause');
        break;
      case 'next':
        await nativeBridge.sendKey('mediaNext');
        break;
      case 'prev':
        await nativeBridge.sendKey('mediaPrevious');
        break;
      case 'vol_up':
        _lastVolumeCached = (_lastVolumeCached + 0.06).clamp(0.0, 1.0);
        await nativeBridge.setVolume(_lastVolumeCached);
        break;
      case 'vol_down':
        _lastVolumeCached = (_lastVolumeCached - 0.06).clamp(0.0, 1.0);
        await nativeBridge.setVolume(_lastVolumeCached);
        break;
      case 'mute':
        _lastMutedCached = !_lastMutedCached;
        await nativeBridge.setMute(_lastMutedCached);
        break;
      case 'slide_next':
        await nativeBridge.sendKey('right');
        break;
      case 'slide_prev':
        await nativeBridge.sendKey('left');
        break;
      case 'slide_start':
        if (isMac) {
          await nativeBridge.sendKey('enter', modifiers: ['cmd']);
        } else {
          await nativeBridge.sendKey('f5');
        }
        break;
      case 'slide_black':
        await nativeBridge.sendKey('b');
        break;
      case 'browser_back':
        await nativeBridge.sendKey('left', modifiers: [isMac ? 'cmd' : 'alt']);
        break;
      case 'browser_forward':
        await nativeBridge.sendKey('right', modifiers: [isMac ? 'cmd' : 'alt']);
        break;
      case 'browser_refresh':
        await nativeBridge.sendKey('r', modifiers: [isMac ? 'cmd' : 'ctrl']);
        break;
      case 'close_tab':
        await nativeBridge.sendKey('w', modifiers: [isMac ? 'cmd' : 'ctrl']);
        break;
      case 'switch_window':
        await nativeBridge.sendKey('tab', modifiers: [isMac ? 'cmd' : 'alt']);
        break;
      case 'show_desktop':
        if (isMac) {
          await nativeBridge.sendKey('f11');
        } else {
          await nativeBridge.sendKey('d', modifiers: ['win']);
        }
        break;
      case 'fullscreen':
        if (isMac) {
          await nativeBridge.sendKey('f', modifiers: ['ctrl', 'cmd']);
        } else {
          await nativeBridge.sendKey('f11');
        }
        break;
      case 'copy':
        await nativeBridge.sendKey('c', modifiers: [isMac ? 'cmd' : 'ctrl']);
        break;
      case 'paste':
        await nativeBridge.sendKey('v', modifiers: [isMac ? 'cmd' : 'ctrl']);
        break;
      case 'undo':
        await nativeBridge.sendKey('z', modifiers: [isMac ? 'cmd' : 'ctrl']);
        break;
      case 'screenshot':
        if (isMac) {
          await nativeBridge.sendKey('3', modifiers: ['cmd', 'shift']);
        } else {
          await nativeBridge.sendKey('s', modifiers: ['win', 'shift']);
        }
        break;
      default:
        await nativeBridge.sendKey(action);
        break;
    }
  }

  Future<void> _tickTelemetry() async {
    if (_sessions.isEmpty) return;
    try {
      final telemetry = await nativeBridge.getTelemetry();
      _lastVolumeCached = (telemetry['volume'] as num?)?.toDouble() ?? _lastVolumeCached;
      _lastMutedCached = telemetry['muted'] as bool? ?? _lastMutedCached;
      final payload = jsonEncode({'type': 'telemetry', ...telemetry});
      for (final s in _sessions.values.toList()) {
        if (s.socket.readyState == WebSocket.open) {
          s.socket.add(payload);
        }
      }
    } catch (_) {}
  }

  // MARK: - Binary Screen Monitor Stream

  void _handleStreamSocket(SecureSocket socket) {
    final buffer = <int>[];
    _StreamClient? client;
    StreamSubscription<Uint8List>? sub;

    sub = socket.listen(
      (chunk) {
        if (client != null) return;
        buffer.addAll(chunk);
        final nlIndex = buffer.indexOf(10); // '\n'
        if (nlIndex >= 0) {
          final line = utf8.decode(buffer.sublist(0, nlIndex), allowMalformed: true).trim();
          buffer.clear();
          try {
            final auth = jsonDecode(line) as Map<String, dynamic>;
            final cid = (auth['clientId'] as String? ?? '').trim();
            final token = auth['deviceToken'] as String? ?? '';
            final tokenHash = HostStorage.hashToken(token);
            final trusted = storage.trustedDevices.any((d) => d.clientId == cid && d.tokenHash == tokenHash);
            if (!trusted || !_sessions.containsKey(cid)) {
              socket.write('{"ok":false,"reason":"unauthorized"}\n');
              socket.close();
              return;
            }
            client = _StreamClient(clientId: cid, socket: socket);
            _streamClients.add(client!);
            socket.write('{"ok":true}\n');
          } catch (_) {
            socket.close();
          }
        } else if (buffer.length > 4096) {
          socket.close();
        }
      },
      onDone: () {
        sub?.cancel();
        if (client != null) {
          client!.isClosing = true;
          _streamClients.remove(client);
        }
      },
      onError: (_) {
        sub?.cancel();
        if (client != null) {
          client!.isClosing = true;
          _streamClients.remove(client);
        }
      },
    );
  }

  void _recomputeMonitorSchedule() {
    if (storage.permissions.privacyPaused || !storage.permissions.allowMonitor) {
      _stopMonitorTimer();
      return;
    }
    final activeSubs = _sessions.values.map((e) => e.monitorSub).whereType<MonitorSubscription>().toList();
    if (activeSubs.isEmpty) {
      _stopMonitorTimer();
      return;
    }

    final targetFps = activeSubs.map((e) => e.fps).reduce((a, b) => a > b ? a : b).clamp(2, 30);
    if (_monitorTimer != null && _currentMonitorFps == targetFps) return;

    _stopMonitorTimer();
    _currentMonitorFps = targetFps;
    final intervalMs = (1000 / targetFps).round().clamp(33, 500);
    _monitorTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) => _pushMonitorFrame());
  }

  void _stopMonitorTimer() {
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _currentMonitorFps = 0;
  }

  Future<void> _pushMonitorFrame() async {
    if (_captureInFlight || _streamClients.isEmpty) return;
    final activeClients = _sessions.values.where((s) => s.monitorSub != null).toList();
    if (activeClients.isEmpty) return;

    _captureInFlight = true;
    try {
      // 以当前最高质量请求为准抓屏（若同一时间多个端按不同显示器，按各自 displayId 分发）
      final subByDisplay = <int, MonitorSubscription>{};
      for (final s in activeClients) {
        final sub = s.monitorSub!;
        final existing = subByDisplay[sub.displayId];
        if (existing == null) {
          subByDisplay[sub.displayId] = MonitorSubscription(
            displayId: sub.displayId,
            maxWidth: sub.maxWidth,
            fps: sub.fps,
            quality: sub.quality,
          );
        } else {
          if (sub.maxWidth > existing.maxWidth) existing.maxWidth = sub.maxWidth;
          if (sub.quality > existing.quality) existing.quality = sub.quality;
        }
      }

      for (final entry in subByDisplay.entries) {
        final cap = await nativeBridge.captureScreenFrame(
          displayId: entry.key,
          maxWidth: entry.value.maxWidth,
          quality: entry.value.quality,
        );
        if (cap == null) continue;

        _frameSeq = (_frameSeq + 1) & 0xFFFFFFFF;
        final packet = _buildBinaryFramePacket(
          displayId: cap.displayId,
          width: cap.width,
          height: cap.height,
          seq: _frameSeq,
          jpeg: cap.jpeg,
        );

        final targetIds = activeClients
            .where((s) => s.monitorSub?.displayId == entry.key)
            .map((s) => s.clientId)
            .toSet();

        for (final sc in _streamClients.toList()) {
          if (!sc.isClosing && targetIds.contains(sc.clientId)) {
            try {
              sc.socket.add(packet);
            } catch (_) {
              sc.isClosing = true;
              _streamClients.remove(sc);
            }
          }
        }
      }
    } finally {
      _captureInFlight = false;
    }
  }

  /// 20 字节大端二进制头 + JPEG Payload:
  /// [0..4]   'HSBF'
  /// [4..8]   uint32 displayId
  /// [8..10]  uint16 width
  /// [10..12] uint16 height
  /// [12..16] uint32 payloadLength
  /// [16..20] uint32 sequence
  Uint8List _buildBinaryFramePacket({
    required int displayId,
    required int width,
    required int height,
    required int seq,
    required Uint8List jpeg,
  }) {
    final total = Uint8List(20 + jpeg.length);
    final bd = ByteData.view(total.buffer);
    total[0] = 0x48; // H
    total[1] = 0x53; // S
    total[2] = 0x42; // B
    total[3] = 0x46; // F
    bd.setUint32(4, displayId, Endian.big);
    bd.setUint16(8, width.clamp(0, 65535), Endian.big);
    bd.setUint16(10, height.clamp(0, 65535), Endian.big);
    bd.setUint32(12, jpeg.length, Endian.big);
    bd.setUint32(16, seq, Endian.big);
    total.setRange(20, total.length, jpeg);
    return total;
  }

  void _sendJson(WebSocket ws, Map<String, dynamic> map) {
    if (ws.readyState == WebSocket.open) {
      ws.add(jsonEncode(map));
    }
  }
}
