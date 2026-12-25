import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../domain/models/remote_constants.dart';
import '../../services/storage_service.dart';
import 'android_tv_certificate.dart';
import 'android_tv_protobuf_codec.dart';

/// Android TV Remote Control Protocol v2 客户端（Ports 6466 / 6467）
class AndroidTVNativeClient extends ChangeNotifier {
  AndroidTVNativeClient({StorageService? storage})
    : _storage = storage ?? StorageService(),
      _certManager = AndroidTVCertificateManager(storage: storage);

  final StorageService _storage;
  final AndroidTVCertificateManager _certManager;

  static const int _standardFeatures =
      (1 << 0) | (1 << 1) | (1 << 2) | (1 << 5) | (1 << 6) | (1 << 9);

  bool isConnected = false;
  bool isConnecting = false;
  bool isPairing = false;
  String? currentDeviceName;
  String? currentHost;
  int currentControlPort = HSBRemoteConstants.androidTVDefaultPort;
  String currentAppPackage = '';
  int currentVolumeLevel = 0;
  int currentVolumeMax = 0;
  bool isMuted = false;

  SecureSocket? _controlSocket;
  SecureSocket? _pairingSocket;
  Uint8List? _clientCertDer;
  Uint8List? _serverCertDer;
  final List<int> _rxBuffer = [];
  int _imeCounter = 0;
  int _imeFieldCounter = 0;

  void Function(String error)? onError;
  void Function()? onPairingRequired;

  Future<void> connect({
    required String host,
    required String deviceName,
    int port = HSBRemoteConstants.androidTVDefaultPort,
  }) async {
    await disconnect(notify: false);
    currentHost = host;
    currentDeviceName = deviceName;
    currentControlPort = port > 0 ? port : HSBRemoteConstants.androidTVDefaultPort;
    isConnecting = true;
    notifyListeners();

    final record = await _storage.loadAndroidPairedRecord(deviceName);
    if (record != null) {
      await _connectControlPort(host: host, port: currentControlPort);
    } else {
      await _startPairing(host: host, port: currentControlPort + 1);
    }
  }

  Future<void> _startPairing({required String host, required int port}) async {
    try {
      isPairing = true;
      notifyListeners();
      final clientId = await _certManager.loadOrCreateClientIdentity();
      _clientCertDer = clientId.certDer;
      _serverCertDer = null;
      final socket = await SecureSocket.connect(
        host,
        port,
        context: clientId.securityContext,
        timeout: const Duration(seconds: 8),
        onBadCertificate: (cert) {
          _serverCertDer = cert.der;
          return true;
        },
      );
      _serverCertDer ??= socket.peerCertificate?.der;
      _pairingSocket = socket;
      socket.listen(
        (data) {
          _rxBuffer.addAll(data);
          while (true) {
            final frame = ProtobufCodec.popLengthPrefixedFrame(_rxBuffer);
            if (frame == null) break;
            _handlePairingFrame(frame);
          }
        },
        onDone: () {
          if (isPairing) {
            isPairing = false;
            isConnecting = false;
            notifyListeners();
          }
        },
        onError: (e) {
          isPairing = false;
          isConnecting = false;
          onError?.call('Android TV 配对失败：$e');
          notifyListeners();
        },
      );
      socket.add(
        PoloMessageBuilder.buildPairingRequest(serviceName: 'androidtvremote'),
      );
    } catch (e) {
      isPairing = false;
      isConnecting = false;
      onError?.call('无法连接 Android TV 配对端口 $port：$e');
      notifyListeners();
    }
  }

  void _handlePairingFrame(Uint8List frame) {
    final r = ProtobufReader(frame);
    while (r.hasMore) {
      final f = r.readNextField();
      if (f == null) break;
      if (f.fieldNumber == 11) {
        _pairingSocket?.add(PoloMessageBuilder.buildOptions());
      } else if (f.fieldNumber == 20) {
        _pairingSocket?.add(PoloMessageBuilder.buildConfiguration());
      } else if (f.fieldNumber == 31) {
        onPairingRequired?.call();
      } else if (f.fieldNumber == 41) {
        _pairingSocket?.close();
        _pairingSocket = null;
        isPairing = false;
        final name = currentDeviceName ?? currentHost ?? 'Android TV';
        _storage.saveAndroidPairedRecord(name, {
          'host': currentHost ?? '',
          'port': currentControlPort,
          'pairedAt': DateTime.now().toIso8601String(),
        });
        if (currentHost != null) {
          _connectControlPort(host: currentHost!, port: currentControlPort);
        }
      } else {
        r.skipField(f.wireType);
      }
    }
  }

  Future<void> submitPin(String pin) async {
    final clean = pin.trim().toUpperCase();
    if (clean.length != 6) {
      onError?.call('请输入电视屏幕上显示的 6 位十六进制配对码');
      return;
    }
    final clientDer = _clientCertDer;
    final serverDer = _serverCertDer;
    if (clientDer == null || serverDer == null || serverDer.isEmpty) {
      onError?.call('缺少配对证书上下文，请重新发起配对');
      return;
    }
    try {
      final secret = AndroidTVCertificateManager.computePairingSecret(
        clientCertDer: clientDer,
        serverCertDer: serverDer,
        pinCode: clean,
      );
      _pairingSocket?.add(PoloMessageBuilder.buildSecret(secret));
    } catch (e) {
      onError?.call(e.toString());
    }
  }

  Future<void> _connectControlPort({
    required String host,
    required int port,
  }) async {
    try {
      _rxBuffer.clear();
      final clientId = await _certManager.loadOrCreateClientIdentity();
      final socket = await SecureSocket.connect(
        host,
        port,
        context: clientId.securityContext,
        timeout: const Duration(seconds: 8),
        onBadCertificate: (_) => true,
      );
      _controlSocket = socket;
      socket.listen(
        (chunk) {
          _rxBuffer.addAll(chunk);
          while (true) {
            final frame = ProtobufCodec.popLengthPrefixedFrame(_rxBuffer);
            if (frame == null) break;
            _handleControlFrame(frame);
          }
        },
        onDone: () {
          isConnected = false;
          isConnecting = false;
          notifyListeners();
        },
        onError: (e) {
          isConnected = false;
          isConnecting = false;
          onError?.call('Android TV 控制通道异常：$e');
          notifyListeners();
        },
      );
    } catch (e) {
      isConnected = false;
      isConnecting = false;
      onError?.call('Android TV 控制通道连接失败：$e');
      notifyListeners();
    }
  }

  void _handleControlFrame(Uint8List frame) {
    final r = ProtobufReader(frame);
    while (r.hasMore) {
      final f = r.readNextField();
      if (f == null) break;
      switch (f.fieldNumber) {
        case 1: // remoteConfigure
          r.skipField(f.wireType);
          _controlSocket?.add(
            AndroidTVRemoteMessageBuilder.buildConfigure(
              features: _standardFeatures,
            ),
          );
        case 2: // remoteSetActive
          r.skipField(f.wireType);
          _controlSocket?.add(
            AndroidTVRemoteMessageBuilder.buildSetActive(_standardFeatures),
          );
        case 8: // remotePingRequest
          final sub = ProtobufReader(r.readLengthDelimited());
          var val1 = 0;
          while (sub.hasMore) {
            final sf = sub.readNextField();
            if (sf == null) break;
            if (sf.fieldNumber == 1) {
              val1 = sub.readVarint();
            } else {
              sub.skipField(sf.wireType);
            }
          }
          _controlSocket?.add(
            AndroidTVRemoteMessageBuilder.buildPingResponse(val1),
          );
        case 40: // remoteStart
          r.skipField(f.wireType);
          isConnected = true;
          isConnecting = false;
          isPairing = false;
          notifyListeners();
        case 50: // remoteSetVolumeLevel
          final sub = ProtobufReader(r.readLengthDelimited());
          while (sub.hasMore) {
            final sf = sub.readNextField();
            if (sf == null) break;
            if (sf.fieldNumber == 4) {
              currentVolumeMax = sub.readVarint();
            } else if (sf.fieldNumber == 5) {
              currentVolumeLevel = sub.readVarint();
            } else if (sf.fieldNumber == 6) {
              isMuted = sub.readVarint() != 0;
            } else {
              sub.skipField(sf.wireType);
            }
          }
          notifyListeners();
        case 20: // remoteImeKeyInject
          final sub = ProtobufReader(r.readLengthDelimited());
          while (sub.hasMore) {
            final sf = sub.readNextField();
            if (sf == null) break;
            if (sf.fieldNumber == 1) {
              final info = ProtobufReader(sub.readLengthDelimited());
              while (info.hasMore) {
                final inf = info.readNextField();
                if (inf == null) break;
                if (inf.fieldNumber == 5) {
                  currentAppPackage = utf8.decode(
                    info.readLengthDelimited(),
                    allowMalformed: true,
                  );
                } else {
                  info.skipField(inf.wireType);
                }
              }
            } else {
              sub.skipField(sf.wireType);
            }
          }
          notifyListeners();
        case 21: // remoteImeBatchEdit
          final sub = ProtobufReader(r.readLengthDelimited());
          while (sub.hasMore) {
            final sf = sub.readNextField();
            if (sf == null) break;
            if (sf.fieldNumber == 1) {
              _imeCounter = sub.readVarint();
            } else if (sf.fieldNumber == 2) {
              _imeFieldCounter = sub.readVarint();
            } else {
              sub.skipField(sf.wireType);
            }
          }
        default:
          r.skipField(f.wireType);
      }
    }
  }

  Future<void> disconnect({bool notify = true}) async {
    await _pairingSocket?.close();
    _pairingSocket = null;
    await _controlSocket?.close();
    _controlSocket = null;
    _rxBuffer.clear();
    isConnected = false;
    isConnecting = false;
    isPairing = false;
    if (notify) notifyListeners();
  }

  void sendKey(int keyCode, {KeyAction action = KeyAction.tap}) {
    final socket = _controlSocket;
    if (!isConnected || socket == null) return;
    final dir = switch (action) {
      KeyAction.press => AndroidTVKeyDirection.startLong,
      KeyAction.release => AndroidTVKeyDirection.endLong,
      KeyAction.tap => AndroidTVKeyDirection.short,
    };
    socket.add(AndroidTVRemoteMessageBuilder.buildKeyInject(keyCode, dir));
  }

  void sendDPad(DPadDirection direction, {KeyAction action = KeyAction.tap}) {
    final code = switch (direction) {
      DPadDirection.up => AndroidTVKeyCode.dpadUp,
      DPadDirection.down => AndroidTVKeyCode.dpadDown,
      DPadDirection.left => AndroidTVKeyCode.dpadLeft,
      DPadDirection.right => AndroidTVKeyCode.dpadRight,
    };
    sendKey(code, action: action);
  }

  void sendSelect({KeyAction action = KeyAction.tap}) =>
      sendKey(AndroidTVKeyCode.dpadCenter, action: action);

  void sendSystemKey(SystemKey key, {KeyAction action = KeyAction.tap}) {
    final code = switch (key) {
      SystemKey.home => AndroidTVKeyCode.home,
      SystemKey.menu => AndroidTVKeyCode.back,
      SystemKey.volumeUp => AndroidTVKeyCode.volumeUp,
      SystemKey.volumeDown => AndroidTVKeyCode.volumeDown,
      SystemKey.mute => AndroidTVKeyCode.volumeMute,
      SystemKey.power => AndroidTVKeyCode.power,
      SystemKey.playPause => AndroidTVKeyCode.mediaPlayPause,
      SystemKey.up => AndroidTVKeyCode.dpadUp,
      SystemKey.down => AndroidTVKeyCode.dpadDown,
      SystemKey.left => AndroidTVKeyCode.dpadLeft,
      SystemKey.right => AndroidTVKeyCode.dpadRight,
      SystemKey.select => AndroidTVKeyCode.dpadCenter,
    };
    sendKey(code, action: action);
  }

  void sendSpecialKey(SpecialKey key) {
    final code = switch (key) {
      SpecialKey.backspace => AndroidTVKeyCode.del,
      SpecialKey.enter => AndroidTVKeyCode.enter,
      SpecialKey.escape => AndroidTVKeyCode.back,
      SpecialKey.space => AndroidTVKeyCode.space,
    };
    sendKey(code);
  }

  void sendText(String text) {
    final socket = _controlSocket;
    if (!isConnected || socket == null || text.isEmpty) return;
    socket.add(
      AndroidTVRemoteMessageBuilder.buildImeBatchEdit(
        imeCounter: _imeCounter,
        fieldCounter: _imeFieldCounter,
        text: text,
      ),
    );
  }

  void launchApp(String uri) {
    final socket = _controlSocket;
    if (!isConnected || socket == null || uri.isEmpty) return;
    socket.add(AndroidTVRemoteMessageBuilder.buildAppLinkLaunch(uri));
  }

  @override
  void dispose() {
    disconnect(notify: false);
    super.dispose();
  }
}
