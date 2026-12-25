import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../domain/models/connection_state.dart';
import '../../../domain/models/discovered_device.dart';
import '../../../domain/models/remote_constants.dart';
import '../../services/platform_bridge.dart';
import '../../services/storage_service.dart';
import '../android_tv/android_tv_native_client.dart';
import '../apple_tv/apple_tv_native_client.dart';
import '../desktop/desktop_host_client.dart';
import '../mac_airplay/mac_media_command_dispatcher.dart';
import '../screen/browser_protocol_client.dart';
import '../screen/screen_commands.dart';
import 'connection_state_machine.dart';

/// 双模协同总控协调器（整合 `DualModeRemoteCoordinator.swift` 与 `RemoteCommandRouter.swift`）
class DualModeRemoteCoordinator extends ChangeNotifier {
  DualModeRemoteCoordinator({
    PlatformBridge? bridge,
    StorageService? storage,
  }) : _bridge = bridge ?? PlatformBridge.instance,
       _storage = storage ?? StorageService(),
       screenClient = HSBBrowserProtocolClient(
         bridge: bridge,
         storage: storage,
       ),
       desktopClient = DesktopHostClient(
         bridge: bridge,
         storage: storage,
       ),
       androidClient = AndroidTVNativeClient(storage: storage),
       appleClient = AppleTVNativeClient(storage: storage) {
    stateMachine.addListener(notifyListeners);
    screenClient.addListener(_onSubClientChanged);
    desktopClient.addListener(_onSubClientChanged);
    androidClient.addListener(_onSubClientChanged);
    appleClient.addListener(_onSubClientChanged);

    desktopClient.onError = _handleClientError;
    androidClient.onError = _handleClientError;
    appleClient.onError = _handleClientError;

    desktopClient.onPairingRequired = () => _requestPin('桌面宿主配对');
    androidClient.onPairingRequired = () => _requestPin('Android TV 配对');
    appleClient.onPairingRequired = () => _requestPin('Apple TV 配对');

    _loadInitialStats();
  }

  final PlatformBridge _bridge;
  final StorageService _storage;

  final HSBConnectionStateMachine stateMachine = HSBConnectionStateMachine();
  final HSBBrowserProtocolClient screenClient;
  final DesktopHostClient desktopClient;
  final AndroidTVNativeClient androidClient;
  final AppleTVNativeClient appleClient;

  StreamSubscription<Map<dynamic, dynamic>>? _discoverySub;
  StreamSubscription<Map<dynamic, dynamic>>? _watchSub;

  final List<DiscoveredDevice> _discoveredDevices = [];
  List<DiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);

  DiscoveredDevice? _currentTarget;
  DiscoveredDevice? get currentTarget => _currentTarget;

  HSBRemoteMode _currentMode = HSBRemoteMode.dual;
  HSBRemoteMode get currentMode => _currentMode;
  set currentMode(HSBRemoteMode mode) {
    if (_currentMode == mode) return;
    _currentMode = mode;
    notifyListeners();
  }

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  bool _isTouchpadSystemOverride = false;
  bool get isTouchpadSystemOverride => _isTouchpadSystemOverride;

  int dailyActionCount = 0;
  int dailyTargetCount = 30;

  void setDailyTargetCount(int count) {
    if (count <= 0) return;
    dailyTargetCount = count;
    _safeNotify();
  }
  bool isWatchReachable = false;
  String watchStatusText = 'Apple Watch 仅 iOS 可用';

  String? pendingPinTitle;
  void Function(String title)? onPinPromptRequested;
  void Function(String message)? onToast;

  // Android/Apple 触控滑动 -> 方向键累加器
  double _swipeAccumX = 0;
  double _swipeAccumY = 0;
  DateTime _lastSwipeAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _nativeTouchActive = false;
  double _nativeTouchX = HSBRemoteConstants.virtualCenter;
  double _nativeTouchY = HSBRemoteConstants.virtualCenter;

  HSBConnectionState get connectionState => stateMachine.currentState;
  bool get isTargetMac => _currentTarget?.isMacDevice ?? false;
  bool get isTargetDesktopHost => _currentTarget?.isDesktopHost ?? false;
  bool get isBrowserConnected => screenClient.isConnected;
  bool get isBrowserReconnecting => screenClient.isReconnecting;
  bool get isNativeConnected =>
      androidClient.isConnected || appleClient.isConnected;
  bool get isUnifiedConnected =>
      isBrowserConnected ||
      isNativeConnected ||
      desktopClient.isConnected ||
      isTargetMac;

  String get targetDeviceName => _currentTarget?.name ?? '';
  String get browserDeviceName => screenClient.deviceName;
  String? get nearbyDiscoveredBrowserTV {
    for (final d in _discoveredDevices) {
      if (d.isBrowserApp) return d.name;
    }
    return null;
  }

  bool get _shouldRouteTouchpadToScreen =>
      isBrowserConnected && !_isTouchpadSystemOverride;

  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _loadInitialStats() async {
    dailyActionCount = await _storage.getDailyActionCount();
    final watch = await _bridge.getWatchStatus();
    if (_disposed) return;
    if (watch['supported'] == true) {
      isWatchReachable = watch['reachable'] == true;
      watchStatusText = isWatchReachable
          ? 'Apple Watch 已连接'
          : (watch['paired'] == true ? 'Apple Watch 已配对' : '未配对手表');
    }
    _safeNotify();
  }

  void _onSubClientChanged() {
    if (desktopClient.isConnected) {
      stateMachine.handle(
        SocketConnectedEvent(
          deviceName: desktopClient.currentDeviceName ?? '电脑桌面',
          mode: HSBRemoteMode.nativeOnly,
        ),
      );
    } else if (androidClient.isConnected) {
      stateMachine.handle(
        SocketConnectedEvent(
          deviceName: androidClient.currentDeviceName ?? 'Android TV',
          mode: isBrowserConnected
              ? HSBRemoteMode.dual
              : HSBRemoteMode.nativeOnly,
        ),
      );
    } else if (appleClient.isConnected) {
      stateMachine.handle(
        SocketConnectedEvent(
          deviceName: appleClient.currentDeviceName ?? 'Apple TV',
          mode: isBrowserConnected
              ? HSBRemoteMode.dual
              : HSBRemoteMode.nativeOnly,
        ),
      );
    } else if (screenClient.isConnected) {
      stateMachine.handle(
        SocketConnectedEvent(
          deviceName: screenClient.deviceName,
          mode: HSBRemoteMode.screenOnly,
        ),
      );
    }
    notifyListeners();
  }

  void _handleClientError(String error) {
    stateMachine.handle(HandshakeFailedEvent(error));
    onToast?.call(error);
  }

  void _requestPin(String title) {
    pendingPinTitle = title;
    stateMachine.handle(const PairingRequiredEvent(pinNeeded: true));
    onPinPromptRequested?.call(title);
  }

  Future<void> startAutoDiscoveryAndConnect() async {
    _ensureDiscoveryListening();
    _ensureWatchListening();
    _isScanning = true;
    if (!isUnifiedConnected) {
      stateMachine.handle(const StartScanningEvent());
    }
    notifyListeners();

    await _bridge.startDiscovery();
    // 自动尝试恢复上次配对的大屏浏览器连接
    if (!screenClient.isConnected) {
      await screenClient.restoreSavedConnectionIfAvailable();
    }
  }

  Future<void> stopDiscovery() async {
    _isScanning = false;
    await _bridge.stopDiscovery();
    notifyListeners();
  }

  void _ensureDiscoveryListening() {
    _discoverySub ??= _bridge.discoveryEvents.listen((event) {
      final type = event['event']?.toString();
      if (type == 'found') {
        final dev = DiscoveredDevice.fromPlatformMap(event);
        // 忽略 Mac 的 _companion-link 端口广播，避免同一台 Mac 重复出现
        if (dev.isMacDevice && dev.serviceType.contains('companion-link')) {
          return;
        }
        final isIpv4 = !dev.host.contains(':');
        final idx = _discoveredDevices.indexWhere(
          (e) => e.id == dev.id || (e.kind == dev.kind && e.name == dev.name),
        );
        if (idx >= 0) {
          final existingIsIpv4 = !_discoveredDevices[idx].host.contains(':');
          // 已有 IPv4 记录时不被 IPv6 link-local 覆盖
          if (existingIsIpv4 && !isIpv4) return;
          _discoveredDevices[idx] = dev;
        } else {
          _discoveredDevices.add(dev);
        }
        notifyListeners();
      } else if (type == 'lost') {
        final name = event['name']?.toString() ?? '';
        _discoveredDevices.removeWhere((e) => e.name == name);
        notifyListeners();
      }
    });
  }

  void _ensureWatchListening() {
    _watchSub ??= _bridge.watchEvents.listen((event) {
      final action = event['action']?.toString() ?? '';
      if (action.isNotEmpty) {
        sendCommandNamed(action);
      }
    });
  }

  void setCurrentTargetDevice(DiscoveredDevice device) {
    _currentTarget = device;
    notifyListeners();
  }

  Future<void> connectToDevice(DiscoveredDevice device) async {
    _currentTarget = device;
    stateMachine.handle(
      RequestConnectEvent(
        deviceName: device.name,
        mode: device.isBrowserApp
            ? HSBRemoteMode.screenOnly
            : HSBRemoteMode.nativeOnly,
      ),
    );
    notifyListeners();

    switch (device.kind) {
      case HSBDeviceKind.desktopHost:
        await desktopClient.connect(
          host: device.host,
          controlPort: device.port,
          streamPort: device.streamPort,
          deviceName: device.name,
          osName: device.osName,
          hostId: device.hostId,
        );
      case HSBDeviceKind.androidTV:
        await androidClient.connect(
          host: device.host,
          deviceName: device.name,
          port: device.port,
        );
      case HSBDeviceKind.appleTV:
        await appleClient.connect(
          host: device.host,
          deviceName: device.name,
          port: device.port,
        );
      case HSBDeviceKind.macAirPlay:
        final ok = await MacMediaCommandDispatcher.verifyAirPlayReceiverService(
          device.host,
        );
        if (ok) {
          stateMachine.handle(
            SocketConnectedEvent(
              deviceName: device.name,
              mode: HSBRemoteMode.nativeOnly,
            ),
          );
        } else {
          stateMachine.handle(
            const HandshakeFailedEvent('未检测到 Mac 隔空播放接收器（端口 7000）'),
          );
        }
      case HSBDeviceKind.browserTV:
        final ok = await screenClient.restoreSavedConnectionIfAvailable();
        if (!ok) {
          stateMachine.handle(
            const HandshakeFailedEvent('请扫描糖葫芦大屏二维码建立 TLS 1.2 加密配对'),
          );
        }
    }
  }

  Future<bool> handleScannedPairingUrl(Uri uri) async {
    final host = uri.host.toLowerCase();
    final q = uri.queryParameters;

    if (host == 'desktop') {
      final ip = q['host'] ?? q['ip'] ?? '';
      final ctrlPort =
          int.tryParse(q['port'] ?? q['controlPort'] ?? '') ??
          HSBRemoteConstants.desktopDefaultControlPort;
      final streamPort =
          int.tryParse(q['streamPort'] ?? '') ??
          HSBRemoteConstants.desktopDefaultStreamPort;
      final name = q['name'] ?? '电脑桌面';
      final os = q['os'] ?? 'desktop';
      final hostId = q['hostId'] ?? q['id'] ?? '';
      final pin = q['pin'];
      final fp = q['fp'] ?? q['fingerprint'];
      if (ip.isEmpty) return false;

      final dev = DiscoveredDevice(
        id: 'desktopHost:${hostId.isNotEmpty ? hostId : ip}:$ctrlPort',
        name: name,
        host: ip,
        port: ctrlPort,
        streamPort: streamPort,
        osName: os,
        hostId: hostId,
        modelName: os,
        kind: HSBDeviceKind.desktopHost,
      );
      _currentTarget = dev;
      notifyListeners();
      await desktopClient.connect(
        host: ip,
        controlPort: ctrlPort,
        streamPort: streamPort,
        deviceName: name,
        osName: os,
        hostId: hostId,
        qrPin: pin,
        expectedFingerprint: fp,
      );
      return true;
    }

    if (host == 'pair') {
      final ok = await screenClient.connectFromPairingUrl(uri);
      if (ok && _currentTarget == null) {
        _currentTarget = DiscoveredDevice(
          id: 'browserTV:${q['host'] ?? ''}',
          name: q['name'] ?? '糖葫芦浏览器',
          host: q['host'] ?? q['ip'] ?? '',
          port:
              int.tryParse(q['port'] ?? '') ??
              HSBRemoteConstants.screenDefaultPort,
          modelName: 'BrowserTV',
          kind: HSBDeviceKind.browserTV,
        );
        notifyListeners();
      }
      return ok;
    }

    return false;
  }

  Future<void> submitPin(String pin) async {
    if (isTargetDesktopHost || desktopClient.isPairing) {
      await desktopClient.submitPin(pin);
    } else if (androidClient.isPairing) {
      await androidClient.submitPin(pin);
    } else if (appleClient.isPairing) {
      await appleClient.submitPin(pin);
    }
  }

  Future<void> disconnectAll() async {
    await Future.wait([
      screenClient.disconnect(userInitiated: true),
      desktopClient.disconnect(),
      androidClient.disconnect(),
      appleClient.disconnect(),
    ]);
    stateMachine.handle(const RequestDisconnectEvent('disconnectAll'));
    notifyListeners();
  }

  void setTouchpadSystemOverride(bool enabled) {
    if (_isTouchpadSystemOverride == enabled) return;
    if (enabled) endCursorPanSession();
    _isTouchpadSystemOverride = enabled;
    notifyListeners();
  }

  Future<void> _recordAction() async {
    dailyActionCount = await _storage.incrementDailyActionCount();
    notifyListeners();
  }

  // MARK: - Command Routing (移植自 RemoteCommandRouter.swift)

  void sendDPad(DPadDirection direction, {KeyAction action = KeyAction.tap}) {
    _bridge.triggerHaptic(style: 'light');
    if (action == KeyAction.tap) _recordAction();

    if (isTargetDesktopHost) {
      if (action == KeyAction.tap || action == KeyAction.press) {
        desktopClient.sendKey(direction.actionName);
      }
      return;
    }
    if (isTargetMac) {
      switch (direction) {
        case DPadDirection.left:
          MacMediaCommandDispatcher.dispatchCommand('backward');
        case DPadDirection.right:
          MacMediaCommandDispatcher.dispatchCommand('forward');
        case DPadDirection.up:
          MacMediaCommandDispatcher.dispatchCommand('volume_up');
        case DPadDirection.down:
          MacMediaCommandDispatcher.dispatchCommand('volume_down');
      }
      return;
    }
    if (_isTouchpadSystemOverride) {
      if (androidClient.isConnected) {
        androidClient.sendDPad(direction, action: action);
        return;
      }
      if (appleClient.isConnected) {
        appleClient.sendSystemKey(
          _dpadToSystemKey(direction),
          action: action,
        );
        return;
      }
    }
    if (_currentMode != HSBRemoteMode.nativeOnly && isBrowserConnected) {
      screenClient.send(HSBScreenCommand.button(direction.actionName));
    } else if (androidClient.isConnected) {
      androidClient.sendDPad(direction, action: action);
    } else if (appleClient.isConnected) {
      appleClient.sendSystemKey(_dpadToSystemKey(direction), action: action);
    }
  }

  void sendSelect({KeyAction action = KeyAction.tap}) {
    _bridge.triggerHaptic(style: 'medium');
    if (action == KeyAction.tap) _recordAction();

    if (isTargetDesktopHost) {
      if (action == KeyAction.tap || action == KeyAction.press) {
        desktopClient.sendKey('enter');
      }
      return;
    }
    if (isTargetMac) {
      MacMediaCommandDispatcher.dispatchCommand('play_pause');
      return;
    }
    if (_isTouchpadSystemOverride) {
      if (androidClient.isConnected) {
        androidClient.sendSelect(action: action);
        return;
      }
      if (appleClient.isConnected) {
        appleClient.sendSystemKey(SystemKey.select, action: action);
        return;
      }
    }
    if (_currentMode != HSBRemoteMode.nativeOnly && isBrowserConnected) {
      screenClient.send(HSBScreenCommand.button(HSBActions.select));
    } else if (androidClient.isConnected) {
      androidClient.sendSelect(action: action);
    } else if (appleClient.isConnected) {
      appleClient.sendSystemKey(SystemKey.select, action: action);
    }
  }

  void sendCursorPan(double dx, double dy) {
    if (isTargetDesktopHost) {
      desktopClient.sendCursorMove(dx, dy);
      return;
    }
    if (isTargetMac) return;
    if (_shouldRouteTouchpadToScreen) {
      screenClient.send(HSBScreenCommand.pan(dx, dy));
      return;
    }
    if (androidClient.isConnected) {
      final now = DateTime.now();
      if (now.difference(_lastSwipeAt).inMilliseconds > 350) {
        _swipeAccumX = 0;
        _swipeAccumY = 0;
      }
      _lastSwipeAt = now;
      _swipeAccumX += dx;
      _swipeAccumY += dy;
      const threshold = 42.0;
      if (_swipeAccumX.abs() >= threshold || _swipeAccumY.abs() >= threshold) {
        if (_swipeAccumX.abs() > _swipeAccumY.abs()) {
          androidClient.sendDPad(
            _swipeAccumX > 0 ? DPadDirection.right : DPadDirection.left,
          );
        } else {
          androidClient.sendDPad(
            _swipeAccumY > 0 ? DPadDirection.down : DPadDirection.up,
          );
        }
        _swipeAccumX = 0;
        _swipeAccumY = 0;
      }
      return;
    }
    if (appleClient.isConnected) {
      const gain = 2.8;
      if (!_nativeTouchActive) {
        _nativeTouchX = HSBRemoteConstants.virtualCenter;
        _nativeTouchY = HSBRemoteConstants.virtualCenter;
        _nativeTouchActive = true;
        appleClient.sendTouchEvent(phase: 1, x: _nativeTouchX, y: _nativeTouchY);
      }
      final nextX = _nativeTouchX + dx * gain;
      final nextY = _nativeTouchY + dy * gain;
      if (nextX < 10 || nextX > 990 || nextY < 10 || nextY > 990) {
        appleClient.sendTouchEvent(phase: 4, x: _nativeTouchX, y: _nativeTouchY);
        appleClient.sendTouchStop();
        _nativeTouchX = (HSBRemoteConstants.virtualCenter + dx * gain).clamp(10, 990);
        _nativeTouchY = (HSBRemoteConstants.virtualCenter + dy * gain).clamp(10, 990);
        appleClient.sendTouchEvent(phase: 1, x: _nativeTouchX, y: _nativeTouchY);
      } else {
        _nativeTouchX = nextX;
        _nativeTouchY = nextY;
      }
      appleClient.sendTouchEvent(phase: 3, x: _nativeTouchX, y: _nativeTouchY);
    }
  }

  void endCursorPanSession() {
    if (!_nativeTouchActive) return;
    _nativeTouchActive = false;
    if (appleClient.isConnected) {
      appleClient.sendTouchEvent(phase: 4, x: _nativeTouchX, y: _nativeTouchY);
      appleClient.sendTouchStop();
    }
  }

  void sendTap({int mode = 1, Offset? point}) {
    _bridge.triggerHaptic(style: 'light');
    if (isTargetDesktopHost) {
      if (mode == 2) {
        desktopClient.sendMouseClick(button: 'left', count: 2);
      } else if (mode == 3) {
        desktopClient.sendMouseClick(button: 'right', count: 1);
      } else {
        desktopClient.sendMouseClick(button: 'left', count: 1);
      }
      return;
    }
    if (isTargetMac) return;
    if (_shouldRouteTouchpadToScreen) {
      screenClient.send(HSBScreenCommand.tap(mode: mode, point: point));
      return;
    }
    if (androidClient.isConnected) {
      if (mode == 2 || mode == 3) {
        androidClient.sendKey(4); // back
      } else {
        androidClient.sendSelect();
      }
      return;
    }
    if (appleClient.isConnected) {
      appleClient.sendSystemKey(mode == 3 ? SystemKey.menu : SystemKey.select);
    }
  }

  void sendScroll(double dx, double dy) {
    if (isTargetDesktopHost) {
      desktopClient.sendMouseScroll(dx, dy);
      return;
    }
    if (isTargetMac) return;
    if (_shouldRouteTouchpadToScreen) {
      screenClient.send(HSBScreenCommand.scroll(dx, dy));
      return;
    }
    if (androidClient.isConnected) {
      _swipeAccumX += dx;
      _swipeAccumY += dy;
      if (_swipeAccumY.abs() >= 50) {
        androidClient.sendDPad(
          _swipeAccumY > 0 ? DPadDirection.down : DPadDirection.up,
        );
        _swipeAccumX = 0;
        _swipeAccumY = 0;
      } else if (_swipeAccumX.abs() >= 50) {
        androidClient.sendDPad(
          _swipeAccumX > 0 ? DPadDirection.right : DPadDirection.left,
        );
        _swipeAccumX = 0;
        _swipeAccumY = 0;
      }
    }
  }

  void sendDrag(DragState state, double dx, double dy) {
    if (isTargetDesktopHost) {
      desktopClient.sendMouseDrag(state: state, dx: dx, dy: dy);
      return;
    }
    if (isBrowserConnected) {
      screenClient.send(HSBScreenCommand.drag(state: state, dx: dx, dy: dy));
    }
  }

  void sendZoom(double scale) {
    if (isTargetDesktopHost) {
      desktopClient.sendMouseZoom(scale);
      return;
    }
    if (isBrowserConnected) {
      screenClient.send(HSBScreenCommand.zoom(scale));
    }
  }

  void sendTextInput(String text, {bool isAtomicReplace = false}) {
    if (text.isEmpty) return;
    if (isTargetDesktopHost) {
      desktopClient.sendText(text);
      return;
    }
    if (isTargetMac) return;
    if (androidClient.isConnected && !isBrowserConnected) {
      androidClient.sendText(text);
      return;
    }
    if (appleClient.isConnected && !isBrowserConnected) {
      appleClient.sendTextInput(text, isAtomicReplace: isAtomicReplace);
      return;
    }
    if (isBrowserConnected) {
      final escaped = text
          .replaceAll('\\', '\\\\')
          .replaceAll('"', '\\"')
          .replaceAll('\n', '\\n');
      final script = isAtomicReplace
          ? "if (document.activeElement && 'value' in document.activeElement) { document.activeElement.value = \"$escaped\"; document.activeElement.dispatchEvent(new Event('input', {bubbles:true})); }"
          : "if (document.activeElement) { document.execCommand('insertText', false, \"$escaped\"); }";
      screenClient.send(HSBScreenCommand.executeJS(script));
    }
  }

  void sendSpecialKey(SpecialKey key) {
    if (isTargetDesktopHost) {
      desktopClient.sendKey(switch (key) {
        SpecialKey.enter => 'enter',
        SpecialKey.backspace => 'backspace',
        SpecialKey.escape => 'escape',
        SpecialKey.space => 'space',
      });
      return;
    }
    if (androidClient.isConnected && !isBrowserConnected) {
      androidClient.sendSpecialKey(key);
      return;
    }
    if (isBrowserConnected) {
      switch (key) {
        case SpecialKey.backspace:
          screenClient.send(
            HSBScreenCommand.executeJS(
              "if (document.activeElement) { document.execCommand('delete'); }",
            ),
          );
        case SpecialKey.enter:
          screenClient.send(HSBScreenCommand.button(HSBActions.select));
        case SpecialKey.escape:
          screenClient.send(HSBScreenCommand.button(HSBActions.menu));
        case SpecialKey.space:
          sendTextInput(' ');
      }
    }
  }

  void sendSystemKey(SystemKey key, {KeyAction action = KeyAction.tap}) {
    _bridge.triggerHaptic(style: 'light');
    if (action == KeyAction.tap) _recordAction();

    if (isTargetDesktopHost) {
      if (action != KeyAction.tap && action != KeyAction.press) return;
      switch (key) {
        case SystemKey.home:
          desktopClient.sendRemoteAction('show_desktop');
        case SystemKey.menu:
          desktopClient.sendKey('escape');
        case SystemKey.volumeUp:
          desktopClient.sendRemoteAction('vol_up');
        case SystemKey.volumeDown:
          desktopClient.sendRemoteAction('vol_down');
        case SystemKey.mute:
          desktopClient.sendRemoteAction('mute');
        case SystemKey.playPause:
          desktopClient.sendRemoteAction('play_pause');
        case SystemKey.up:
          desktopClient.sendKey('up');
        case SystemKey.down:
          desktopClient.sendKey('down');
        case SystemKey.left:
          desktopClient.sendKey('left');
        case SystemKey.right:
          desktopClient.sendKey('right');
        case SystemKey.select:
          desktopClient.sendKey('enter');
        case SystemKey.power:
          desktopClient.sendPowerAction('lock');
      }
      return;
    }
    if (isTargetMac) {
      final cmd = switch (key) {
        SystemKey.home => 'home',
        SystemKey.menu => 'back',
        SystemKey.volumeUp => 'volume_up',
        SystemKey.volumeDown => 'volume_down',
        SystemKey.mute => 'mute',
        SystemKey.playPause => 'play_pause',
        SystemKey.up => 'up',
        SystemKey.down => 'down',
        SystemKey.left => 'left',
        SystemKey.right => 'right',
        SystemKey.select => 'select',
        SystemKey.power => 'mute',
      };
      MacMediaCommandDispatcher.dispatchCommand(cmd);
      return;
    }
    if (androidClient.isConnected) {
      if (_currentMode == HSBRemoteMode.nativeOnly ||
          !isBrowserConnected ||
          key == SystemKey.volumeUp ||
          key == SystemKey.volumeDown ||
          key == SystemKey.mute ||
          key == SystemKey.power) {
        if (key == SystemKey.home) setTouchpadSystemOverride(true);
        androidClient.sendSystemKey(key, action: action);
        return;
      }
    }
    if (isBrowserConnected && _currentMode != HSBRemoteMode.nativeOnly) {
      switch (key) {
        case SystemKey.menu:
          screenClient.send(HSBScreenCommand.button(HSBActions.menu));
        case SystemKey.volumeUp:
          screenClient.send(HSBScreenCommand.volume(HSBActions.volumeUp));
        case SystemKey.volumeDown:
          screenClient.send(HSBScreenCommand.volume(HSBActions.volumeDown));
        case SystemKey.mute:
          screenClient.send(HSBScreenCommand.volume(HSBActions.toggleMute));
        case SystemKey.playPause:
          screenClient.send(HSBScreenCommand.media(MediaAction.play));
        case SystemKey.home:
          screenClient.send(HSBScreenCommand.pageAction(PageAction.home));
        case SystemKey.power:
          appleClient.sendSystemKey(SystemKey.power, action: action);
        default:
          screenClient.send(HSBScreenCommand.button(key.name));
      }
      return;
    }
    if (appleClient.isConnected) {
      appleClient.sendSystemKey(key, action: action);
    }
  }

  void sendPageAction(PageAction action) {
    if (isBrowserConnected) {
      setTouchpadSystemOverride(false);
      screenClient.send(HSBScreenCommand.pageAction(action));
    } else if (androidClient.isConnected) {
      switch (action) {
        case PageAction.back:
          androidClient.sendKey(4);
        case PageAction.forward:
          androidClient.sendDPad(DPadDirection.right);
        case PageAction.reload:
          androidClient.sendKey(285);
        case PageAction.home:
          androidClient.sendKey(3);
      }
    } else if (appleClient.isConnected) {
      appleClient.sendSystemKey(
        action == PageAction.home ? SystemKey.home : SystemKey.menu,
      );
    }
  }

  void sendBrowserMenu() {
    if (isBrowserConnected) {
      screenClient.send(HSBScreenCommand.raw({'action': HSBActions.showMenu}));
    } else if (androidClient.isConnected) {
      androidClient.sendSystemKey(SystemKey.playPause);
    }
  }

  void sendCursorModePicker() {
    if (isBrowserConnected) {
      screenClient.send(
        HSBScreenCommand.raw({'action': HSBActions.cursorMode}),
      );
    }
  }

  void launchApp({required String bundleId, String? url}) {
    if (url != null && url.isNotEmpty) {
      if (androidClient.isConnected) {
        androidClient.launchApp(url);
        return;
      }
      if (isBrowserConnected && url.startsWith('http')) {
        screenClient.send(HSBScreenCommand.openUrl(url));
        return;
      }
    }
    if (appleClient.isConnected) {
      appleClient.launchApp(bundleId);
    }
  }

  Future<void> wakeCurrentDevice() async {
    final host = _currentTarget?.host;
    final name = _currentTarget?.name;
    final ok = await appleClient.wakeDevice(host: host, deviceName: name);
    onToast?.call(ok ? '已唤醒目标设备' : '已发送唤醒信号，请稍候重试连接');
  }

  void sendCommandNamed(String name) {
    switch (name.toLowerCase()) {
      case 'up':
        sendDPad(DPadDirection.up);
      case 'down':
        sendDPad(DPadDirection.down);
      case 'left':
        sendDPad(DPadDirection.left);
      case 'right':
        sendDPad(DPadDirection.right);
      case 'select':
      case 'enter':
      case 'ok':
        sendSelect();
      case 'menu':
      case 'back':
        sendSystemKey(SystemKey.menu);
      case 'home':
        sendSystemKey(SystemKey.home);
      case 'play':
      case 'pause':
      case 'playpause':
      case 'play_pause':
        sendSystemKey(SystemKey.playPause);
      case 'volume_up':
        sendSystemKey(SystemKey.volumeUp);
      case 'volume_down':
        sendSystemKey(SystemKey.volumeDown);
      case 'mute':
        sendSystemKey(SystemKey.mute);
      case 'power':
        sendSystemKey(SystemKey.power);
      default:
        if (isBrowserConnected) {
          screenClient.sendPayload({'action': name});
        }
    }
  }

  SystemKey _dpadToSystemKey(DPadDirection d) => switch (d) {
    DPadDirection.up => SystemKey.up,
    DPadDirection.down => SystemKey.down,
    DPadDirection.left => SystemKey.left,
    DPadDirection.right => SystemKey.right,
  };

  @override
  void dispose() {
    _disposed = true;
    _discoverySub?.cancel();
    _watchSub?.cancel();
    stateMachine.dispose();
    screenClient.dispose();
    desktopClient.dispose();
    androidClient.dispose();
    appleClient.dispose();
    super.dispose();
  }
}
