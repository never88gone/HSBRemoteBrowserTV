import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../domain/models/remote_constants.dart';
import '../../services/storage_service.dart';
import '../../services/wake_on_lan_service.dart';
import 'apple_tv_crypto.dart';
import 'apple_tv_wire.dart';
import 'binary_plist_rti.dart';
import 'opack_messages.dart';

enum _CompanionPhase { idle, psM2, psM4, psM6, pvM2, pvM4, session }

/// 完整纯 Dart Apple TV 原生 Companion 协议客户端（Android + iOS 全跨平台）
/// 支持 SRP-6a Pair-Setup M1-M6、X25519 Pair-Verify M1-M4、ChaCha20-Poly1305
/// 加密帧通道、HID 按键、1000x1000 触控流、App 启动、RTI 文本输入与 WoL 唤醒。
class AppleTVNativeClient extends ChangeNotifier {
  AppleTVNativeClient({StorageService? storage})
    : _storage = storage ?? StorageService();

  final StorageService _storage;
  final EncryptedFrameTransport _transport = EncryptedFrameTransport();

  static const List<int> _knockPorts = [3689, 7000, 49152, 49153];

  bool isConnected = false;
  bool isConnecting = false;
  bool isPairing = false;
  String? currentHost;
  String? currentDeviceName;
  int currentPort = HSBRemoteConstants.companionDefaultPort;

  Socket? _socket;
  final List<int> _rxBuffer = [];
  _CompanionPhase _phase = _CompanionPhase.idle;
  HapPairSetupSession? _pairSetup;
  CompanionPairVerifySession? _pairVerify;
  Uint8List? _pendingM2Tlv;
  Uint8List? _textSessionUuid;
  int _txnCounter = Random().nextInt(60000) + 1;
  final Stopwatch _touchClock = Stopwatch()..start();
  Timer? _keepaliveTimer;
  Future<void> _sendChain = Future.value();

  void Function(String error)? onError;
  void Function()? onPairingRequired;

  int _nextTxn() => _txnCounter++;

  Future<void> connect({
    required String host,
    required String deviceName,
    int port = HSBRemoteConstants.companionDefaultPort,
  }) async {
    await disconnect(notify: false);
    currentHost = host;
    currentDeviceName = deviceName;
    currentPort = port > 0 ? port : HSBRemoteConstants.companionDefaultPort;
    isConnecting = true;
    notifyListeners();

    try {
      final socket = await Socket.connect(
        host,
        currentPort,
        timeout: const Duration(seconds: 6),
      );
      _socket = socket;
      _rxBuffer.clear();
      _transport.reset();

      socket.listen(
        (chunk) {
          _rxBuffer.addAll(chunk);
          _drainFrames();
        },
        onDone: () => _handleDisconnect('Apple TV 连接已断开'),
        onError: (e) => _handleDisconnect('Apple TV 通道异常：$e'),
      );

      final savedJson = await _storage.loadAppleTVCredentials(deviceName);
      if (savedJson != null) {
        final creds = AppleTVPairingCredentials.fromJson(savedJson);
        await _startPairVerify(creds);
      } else {
        await _startPairSetup();
      }
    } catch (e) {
      isConnecting = false;
      isConnected = false;
      onError?.call('Apple TV 暂未响应（可能处于休眠待机状态），请点击唤醒重试');
      notifyListeners();
    }
  }

  Future<void> _startPairSetup() async {
    final clientId = await _storage.getOrCreateClientUuid();
    final ps = HapPairSetupSession(
      clientId: clientId,
      displayName: 'Tanghulu Remote',
    );
    _pairSetup = ps;
    _phase = _CompanionPhase.psM2;
    isPairing = true;
    notifyListeners();

    final frame = CompanionFrame(
      type: CompanionFrameType.psStart,
      payload: OpackMessages.wrapPsStart(ps.buildM1()),
    );
    _socket?.add(frame.encode());
  }

  Future<void> _startPairVerify(AppleTVPairingCredentials creds) async {
    final pv = CompanionPairVerifySession(credentials: creds);
    _pairVerify = pv;
    _phase = _CompanionPhase.pvM2;
    final m1 = await pv.buildM1();
    final frame = CompanionFrame(
      type: CompanionFrameType.pvStart,
      payload: OpackMessages.wrapPvStart(m1),
    );
    _socket?.add(frame.encode());
  }

  Future<void> submitPin(String pin) async {
    final ps = _pairSetup;
    final m2 = _pendingM2Tlv;
    if (ps == null || m2 == null || pin.trim().isEmpty) return;
    _pendingM2Tlv = null;

    try {
      final m3 = await ps.processM2(m2, pin: pin.trim());
      _phase = _CompanionPhase.psM4;
      _socket?.add(
        CompanionFrame(
          type: CompanionFrameType.psNext,
          payload: OpackMessages.wrapPsNext(m3),
        ).encode(),
      );
    } catch (e) {
      onError?.call('Apple TV PIN 配对失败：$e');
      await disconnect();
    }
  }

  void _drainFrames() {
    while (true) {
      final CompanionFrame? frame;
      try {
        frame = CompanionFrame.read(_rxBuffer);
      } catch (e) {
        _handleDisconnect('Companion 帧损坏：$e');
        return;
      }
      if (frame == null) break;
      _handleFrame(frame);
    }
  }

  Future<void> _handleFrame(CompanionFrame frame) async {
    try {
      switch (_phase) {
        case _CompanionPhase.psM2:
          final tlv = OpackMessages.extractPairingData(frame.payload);
          if (tlv == null) throw const FormatException('M2 missing _pd');
          _pendingM2Tlv = tlv;
          isConnecting = false;
          isPairing = true;
          notifyListeners();
          onPairingRequired?.call();

        case _CompanionPhase.psM4:
          final tlv = OpackMessages.extractPairingData(frame.payload);
          if (tlv == null || _pairSetup == null) {
            throw const FormatException('M4 missing _pd');
          }
          final m5 = await _pairSetup!.processM4(tlv);
          _phase = _CompanionPhase.psM6;
          _socket?.add(
            CompanionFrame(
              type: CompanionFrameType.psNext,
              payload: OpackMessages.wrapPsNext(m5),
            ).encode(),
          );

        case _CompanionPhase.psM6:
          final tlv = OpackMessages.extractPairingData(frame.payload);
          if (tlv == null || _pairSetup == null) {
            throw const FormatException('M6 missing _pd');
          }
          final creds = await _pairSetup!.processM6(tlv);
          final key = currentDeviceName ?? currentHost ?? 'Apple TV';
          await _storage.saveAppleTVCredentials(key, creds.toJson());
          isPairing = false;
          await _startPairVerify(creds);

        case _CompanionPhase.pvM2:
          final tlv = OpackMessages.extractPairingData(frame.payload);
          if (tlv == null || _pairVerify == null) {
            throw const FormatException('PV M2 missing _pd');
          }
          final m3 = await _pairVerify!.processM2(tlv);
          _phase = _CompanionPhase.pvM4;
          _socket?.add(
            CompanionFrame(
              type: CompanionFrameType.pvNext,
              payload: OpackMessages.wrapPairingData(m3),
            ).encode(),
          );

        case _CompanionPhase.pvM4:
          final tlv = OpackMessages.extractPairingData(frame.payload);
          if (tlv == null || _pairVerify == null) {
            throw const FormatException('PV M4 missing _pd');
          }
          _pairVerify!.verifyM4(tlv);
          _transport.installSessionKeys(
            encryptKey: _pairVerify!.sessionEncryptKey!,
            decryptKey: _pairVerify!.sessionDecryptKey!,
          );
          _phase = _CompanionPhase.session;
          isConnected = true;
          isConnecting = false;
          isPairing = false;
          await _sendSessionInit();
          _startKeepalive();
          notifyListeners();

        case _CompanionPhase.session:
          if (frame.type == CompanionFrameType.eOpack && _transport.isReady) {
            final plain = await _transport.open(frame.payload);
            _handleSessionMessage(plain);
          }

        case _CompanionPhase.idle:
          break;
      }
    } catch (e) {
      if (_phase == _CompanionPhase.pvM2 || _phase == _CompanionPhase.pvM4) {
        // 凭据失效，自动清除并回退重新配对
        final key = currentDeviceName ?? currentHost;
        if (key != null) await _storage.removeAppleTVCredentials(key);
        await _startPairSetup();
        return;
      }
      _handleDisconnect('Apple TV 协议异常：$e');
    }
  }

  Future<void> _sendSessionInit() async {
    final clientId = await _storage.getOrCreateClientUuid();
    _sendEncrypted(
      OpackMessages.systemInfo(
        clientId: clientId,
        name: '糖葫芦遥控器',
        txn: _nextTxn(),
      ),
    );
    _sendEncrypted(OpackMessages.touchStart(_nextTxn()));
    _sendEncrypted(
      OpackMessages.sessionStart(
        txn: _nextTxn(),
        localSid: Random().nextInt(0x7FFFFFFF),
      ),
    );
    _sendEncrypted(OpackMessages.tvrcSessionStart(_nextTxn()));
    _sendEncrypted(OpackMessages.textInputStart(_nextTxn()));
  }

  void _handleSessionMessage(Uint8List plain) {
    final decoded = OpackCodec.unpack(plain);
    if (decoded is! Map) return;
    final id = decoded['_i']?.toString();
    final txn = decoded['_x'];
    final content = decoded['_c'];

    if (id == '_heartbeat' && txn is int) {
      _sendEncrypted(OpackMessages.heartbeatResponse(txn));
    } else if (id == '_ping' && txn is int) {
      _sendEncrypted(OpackMessages.pongResponse(txn));
    } else if (content is Map && content['_tiD'] is Uint8List) {
      _textSessionUuid = content['_tiD'] as Uint8List;
    }
  }

  void _sendEncrypted(Uint8List opackPlain) {
    if (!_transport.isReady || _socket == null) return;
    _sendChain = _sendChain.then((_) async {
      if (!_transport.isReady || _socket == null) return;
      try {
        final sealed = await _transport.seal(opackPlain);
        _socket?.add(
          CompanionFrame(type: CompanionFrameType.eOpack, payload: sealed)
              .encode(),
        );
      } catch (_) {}
    });
  }

  void _startKeepalive() {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (isConnected) {
        _sendEncrypted(OpackMessages.heartbeatResponse(_nextTxn()));
      }
    });
  }

  void _handleDisconnect(String reason) {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;
    _socket?.destroy();
    _socket = null;
    _transport.reset();
    _phase = _CompanionPhase.idle;
    final hadSession = isConnected || isConnecting || isPairing;
    isConnected = false;
    isConnecting = false;
    isPairing = false;
    if (hadSession) {
      onError?.call(reason);
      notifyListeners();
    }
  }

  Future<void> disconnect({bool notify = true}) async {
    _keepaliveTimer?.cancel();
    _keepaliveTimer = null;
    await _socket?.close();
    _socket = null;
    _rxBuffer.clear();
    _transport.reset();
    _phase = _CompanionPhase.idle;
    _pairSetup = null;
    _pairVerify = null;
    _pendingM2Tlv = null;
    isConnected = false;
    isConnecting = false;
    isPairing = false;
    if (notify) notifyListeners();
  }

  Future<void> forgetCredentials(String deviceKey) async {
    await _storage.removeAppleTVCredentials(deviceKey);
    if (currentDeviceName == deviceKey) {
      await disconnect();
    }
  }

  void sendSystemKey(SystemKey key, {KeyAction action = KeyAction.tap}) {
    if (!isConnected) return;
    final code = key.nativeButtonCode;
    if (action == KeyAction.press) {
      _sendEncrypted(
        OpackMessages.hidCommand(keycode: code, state: 1, txn: _nextTxn()),
      );
    } else if (action == KeyAction.release) {
      _sendEncrypted(
        OpackMessages.hidCommand(keycode: code, state: 2, txn: _nextTxn()),
      );
    } else {
      _sendEncrypted(
        OpackMessages.hidCommand(keycode: code, state: 1, txn: _nextTxn()),
      );
      _sendEncrypted(
        OpackMessages.hidCommand(keycode: code, state: 2, txn: _nextTxn()),
      );
    }
  }

  void sendTouchEvent({
    required int phase,
    required double x,
    required double y,
  }) {
    if (!isConnected) return;
    _sendEncrypted(
      OpackMessages.touchEvent(
        x: x,
        y: y,
        phase: phase,
        txn: _nextTxn(),
        nanoseconds: _touchClock.elapsedMicroseconds * 1000,
      ),
    );
  }

  void sendTouchStop() {
    if (!isConnected) return;
    _sendEncrypted(OpackMessages.touchStop(_nextTxn()));
  }

  void sendTextInput(String text, {bool isAtomicReplace = false}) {
    if (!isConnected || _textSessionUuid == null || _textSessionUuid!.length != 16) {
      return;
    }
    final tiD = isAtomicReplace
        ? RtiTextOperations.assertPayload(
            sessionUuid: _textSessionUuid!,
            text: text,
          )
        : RtiTextOperations.inputPayload(
            sessionUuid: _textSessionUuid!,
            text: text,
          );
    _sendEncrypted(
      OpackMessages.textInputCommand(tiD: tiD, txn: _nextTxn()),
    );
  }

  void sendMuteToggle() {
    sendSystemKey(SystemKey.mute);
  }

  void launchApp(String bundleId) {
    if (!isConnected || bundleId.isEmpty) return;
    _sendEncrypted(
      OpackMessages.launchApp(bundleId: bundleId, txn: _nextTxn()),
    );
  }

  Future<bool> wakeDevice({String? host, String? deviceName}) async {
    final targetHost = (host ?? currentHost ?? '').trim();
    final targetName = (deviceName ?? currentDeviceName ?? 'Apple TV').trim();
    if (targetHost.isEmpty) return false;

    final mac = await _storage.loadMacAddress(targetName);
    if (mac != null && mac.isNotEmpty) {
      try {
        await WakeOnLanService.send(mac: mac, targetIp: targetHost);
      } catch (_) {}
    }

    for (var attempt = 0; attempt < 4; attempt++) {
      final results = await Future.wait(
        _knockPorts.map((p) => probeTcp(targetHost, p, timeoutMs: 900)),
      );
      if (results.any((ok) => ok)) return true;
      if (mac != null && mac.isNotEmpty) {
        try {
          await WakeOnLanService.send(mac: mac, targetIp: targetHost);
        } catch (_) {}
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    return false;
  }

  static Future<bool> probeTcp(
    String host,
    int port, {
    int timeoutMs = 1500,
  }) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeoutMs),
      );
      await socket.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    disconnect(notify: false);
    super.dispose();
  }
}
