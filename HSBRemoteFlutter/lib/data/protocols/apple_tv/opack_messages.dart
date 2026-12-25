import 'dart:convert';
import 'dart:typed_data';

import 'apple_tv_wire.dart';

/// Companion 配对与会话 OPACK 报文构建器（移植自 `OPACKPairingPayloads.swift` 与 `OPACKMessageBuilder.swift`）
abstract final class OpackMessages {
  static Uint8List wrapPsStart(Uint8List tlvData) => OpackCodec.pack({
    '_pd': tlvData,
    '_pwTy': 1,
  });

  static Uint8List wrapPsNext(Uint8List tlvData) => OpackCodec.pack({
    '_pd': tlvData,
    '_pwTy': 1,
  });

  static Uint8List wrapPvStart(Uint8List tlvData) => OpackCodec.pack({
    '_pd': tlvData,
    '_auTy': 4,
  });

  static Uint8List wrapPairingData(Uint8List tlvData) => OpackCodec.pack({
    '_pd': tlvData,
  });

  static Uint8List? extractPairingData(Uint8List opack) {
    final decoded = OpackCodec.unpack(opack);
    if (decoded is Map) {
      final pd = decoded['_pd'];
      if (pd is Uint8List) return pd;
    }
    return null;
  }

  static Uint8List heartbeatResponse(int txn) => OpackCodec.pack({
    '_i': '_heartbeat',
    '_t': 3,
    '_x': txn,
  });

  static Uint8List pongResponse(int txn) => OpackCodec.pack({
    '_i': '_pong',
    '_t': 3,
    '_x': txn,
  });

  static Uint8List systemInfo({
    required String clientId,
    required String name,
    required int txn,
  }) => OpackCodec.pack({
    '_i': '_systemInfo',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{
      '_bf': 0,
      '_cf': 512,
      '_clFl': 128,
      '_i': clientId,
      '_idsID': Uint8List.fromList(utf8.encode(clientId)),
      '_pubID': clientId,
      '_sf': 256,
      '_sv': '170.18',
      'model': 'FlutterRemote',
      'name': name,
    },
  });

  static Uint8List touchStart(int txn) => OpackCodec.pack({
    '_i': '_touchStart',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{'_height': 1000, '_tFl': 0, '_width': 1000},
  });

  static Uint8List touchEvent({
    required double x,
    required double y,
    required int phase,
    required int txn,
    required int nanoseconds,
  }) => OpackCodec.pack({
    '_i': '_hidT',
    '_t': 1,
    '_x': txn,
    '_c': <String, Object?>{
      '_cx': x.round(),
      '_cy': y.round(),
      '_tPh': phase,
      '_tFg': 1,
      '_ns': nanoseconds,
    },
  });

  static Uint8List touchStop(int txn) => OpackCodec.pack({
    '_i': '_touchStop',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{'_i': 1},
  });

  static Uint8List hidCommand({
    required int keycode,
    required int state, // 1=down, 2=up
    required int txn,
  }) => OpackCodec.pack({
    '_i': '_hidC',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{'_hBtS': state, '_hidC': keycode},
  });

  static Uint8List sessionStart({required int txn, required int localSid}) =>
      OpackCodec.pack({
        '_i': '_sessionStart',
        '_t': 2,
        '_x': txn,
        '_c': <String, Object?>{
          '_srvT': 'com.apple.tvremoteservices',
          '_sid': localSid,
        },
      });

  static Uint8List tvrcSessionStart(int txn) => OpackCodec.pack({
    '_i': 'TVRCSessionStart',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{'ProtocolVersionKey': '1.2'},
  });

  static Uint8List textInputStart(int txn) => OpackCodec.pack({
    '_i': '_tiStart',
    '_t': 2,
    '_x': txn,
    '_c': <String, Object?>{},
  });

  static Uint8List textInputCommand({
    required Uint8List tiD,
    required int txn,
  }) => OpackCodec.pack({
    '_i': '_tiC',
    '_t': 1,
    '_x': txn,
    '_c': <String, Object?>{'_tiV': 1, '_tiD': tiD},
  });

  static Uint8List launchApp({required String bundleId, required int txn}) =>
      OpackCodec.pack({
        '_i': '_launchApp',
        '_t': 2,
        '_x': txn,
        '_c': <String, Object?>{'_bundleID': bundleId},
      });
}
