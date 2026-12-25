import 'dart:convert';
import 'dart:typed_data';

/// Google Android TV Remote Control Protocol v2 Protobuf Wire 编解码器
/// （移植自 `AndroidTVProtobufCodec.swift`）
enum ProtobufWireType {
  varint(0),
  fixed64(1),
  lengthDelimited(2),
  startGroup(3),
  endGroup(4),
  fixed32(5);

  const ProtobufWireType(this.raw);
  final int raw;

  static ProtobufWireType? fromRaw(int raw) {
    for (final t in values) {
      if (t.raw == raw) return t;
    }
    return null;
  }
}

class ProtobufCodec {
  static Uint8List encodeVarint(int value) {
    var v = value;
    final out = BytesBuilder(copy: false);
    while (v >= 0x80 || v < 0) {
      out.addByte((v & 0x7F) | 0x80);
      v = v >>> 7;
    }
    out.addByte(v);
    return out.toBytes();
  }

  static Uint8List wrapLengthPrefixed(Uint8List payload) {
    final out = BytesBuilder(copy: false)
      ..add(encodeVarint(payload.length))
      ..add(payload);
    return out.toBytes();
  }

  static Uint8List? popLengthPrefixedFrame(
    List<int> buffer, {
    int maxFrameBytes = 4 * 1024 * 1024,
  }) {
    if (buffer.isEmpty) return null;
    var offset = 0;
    var shift = 0;
    var lengthValue = 0;
    var complete = false;

    while (offset < buffer.length) {
      final byte = buffer[offset++];
      if (shift >= 64) throw const FormatException('Malformed varint');
      lengthValue |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) {
        complete = true;
        break;
      }
      shift += 7;
    }
    if (!complete) return null;
    if (lengthValue > maxFrameBytes) {
      throw FormatException('Protobuf frame too large: $lengthValue');
    }
    if (buffer.length < offset + lengthValue) return null;

    final payload = Uint8List.fromList(
      buffer.sublist(offset, offset + lengthValue),
    );
    buffer.removeRange(0, offset + lengthValue);
    return payload;
  }
}

class ProtobufWriter {
  final BytesBuilder _builder = BytesBuilder(copy: false);

  Uint8List toBytes() => _builder.toBytes();

  void writeVarintField(int fieldNumber, int value) {
    final tag = (fieldNumber << 3) | ProtobufWireType.varint.raw;
    _builder
      ..add(ProtobufCodec.encodeVarint(tag))
      ..add(ProtobufCodec.encodeVarint(value));
  }

  void writeBoolField(int fieldNumber, bool value) {
    writeVarintField(fieldNumber, value ? 1 : 0);
  }

  void writeBytesField(int fieldNumber, Uint8List bytes) {
    final tag = (fieldNumber << 3) | ProtobufWireType.lengthDelimited.raw;
    _builder
      ..add(ProtobufCodec.encodeVarint(tag))
      ..add(ProtobufCodec.encodeVarint(bytes.length))
      ..add(bytes);
  }

  void writeStringField(int fieldNumber, String value) {
    writeBytesField(fieldNumber, Uint8List.fromList(utf8.encode(value)));
  }

  void writeMessageField(
    int fieldNumber,
    void Function(ProtobufWriter w) encode,
  ) {
    final sub = ProtobufWriter();
    encode(sub);
    writeBytesField(fieldNumber, sub.toBytes());
  }
}

class ProtobufReader {
  ProtobufReader(this._data);
  final Uint8List _data;
  int _offset = 0;

  bool get hasMore => _offset < _data.length;

  int readVarint() {
    var result = 0;
    var shift = 0;
    while (_offset < _data.length) {
      final byte = _data[_offset++];
      if (shift >= 64) throw const FormatException('Malformed varint');
      result |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) return result;
      shift += 7;
    }
    throw const FormatException('Truncated varint');
  }

  ({int fieldNumber, ProtobufWireType wireType})? readNextField() {
    if (!hasMore) return null;
    final tag = readVarint();
    final wireType = ProtobufWireType.fromRaw(tag & 0x07);
    if (wireType == null) {
      throw FormatException('Unsupported wire type: ${tag & 0x07}');
    }
    final fieldNumber = tag >>> 3;
    if (fieldNumber <= 0) throw const FormatException('Invalid field number');
    return (fieldNumber: fieldNumber, wireType: wireType);
  }

  Uint8List readLengthDelimited() {
    final len = readVarint();
    if (_offset + len > _data.length) {
      throw const FormatException('Truncated length-delimited field');
    }
    final slice = Uint8List.sublistView(_data, _offset, _offset + len);
    _offset += len;
    return Uint8List.fromList(slice);
  }

  void skipField(ProtobufWireType wireType) {
    switch (wireType) {
      case ProtobufWireType.varint:
        readVarint();
      case ProtobufWireType.fixed64:
        _offset += 8;
      case ProtobufWireType.lengthDelimited:
        readLengthDelimited();
      case ProtobufWireType.fixed32:
        _offset += 4;
      case ProtobufWireType.startGroup:
      case ProtobufWireType.endGroup:
        throw FormatException('Unsupported group wire type: $wireType');
    }
  }
}

abstract final class AndroidTVKeyCode {
  static const int unknown = 0;
  static const int home = 3;
  static const int back = 4;
  static const int dpadUp = 19;
  static const int dpadDown = 20;
  static const int dpadLeft = 21;
  static const int dpadRight = 22;
  static const int dpadCenter = 23;
  static const int volumeUp = 24;
  static const int volumeDown = 25;
  static const int power = 26;
  static const int space = 62;
  static const int enter = 66;
  static const int del = 67;
  static const int menu = 82;
  static const int search = 84;
  static const int mediaPlayPause = 85;
  static const int mediaStop = 86;
  static const int mediaNext = 87;
  static const int mediaPrevious = 88;
  static const int mediaRewind = 89;
  static const int mediaFastForward = 90;
  static const int mute = 91;
  static const int volumeMute = 164;
  static const int channelUp = 166;
  static const int channelDown = 167;
  static const int refresh = 285;
}

abstract final class AndroidTVKeyDirection {
  static const int startLong = 1;
  static const int endLong = 2;
  static const int short = 3;
}

/// 构造 Android TV Remote v2 控制报文
abstract final class AndroidTVRemoteMessageBuilder {
  static Uint8List buildConfigure({
    required int features,
    String model = 'HSBRemote',
    String vendor = 'Tanghulu',
    String packageName = 'com.nevergone.hsbremote',
    String appVersion = '1.0.6',
  }) {
    final w = ProtobufWriter();
    w.writeMessageField(1, (cfg) {
      cfg.writeVarintField(1, features);
      cfg.writeMessageField(2, (info) {
        info
          ..writeStringField(1, model)
          ..writeStringField(2, vendor)
          ..writeStringField(5, packageName)
          ..writeStringField(6, appVersion);
      });
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildSetActive(int features) {
    final w = ProtobufWriter();
    w.writeMessageField(2, (sub) {
      sub.writeVarintField(1, features);
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildPingResponse(int val1) {
    final w = ProtobufWriter();
    w.writeMessageField(9, (sub) {
      sub.writeVarintField(1, val1);
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildKeyInject(int keyCode, int direction) {
    final w = ProtobufWriter();
    w.writeMessageField(10, (sub) {
      sub
        ..writeVarintField(1, keyCode)
        ..writeVarintField(2, direction);
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildImeBatchEdit({
    required int imeCounter,
    required int fieldCounter,
    required String text,
  }) {
    final w = ProtobufWriter();
    w.writeMessageField(22, (sub) {
      sub
        ..writeVarintField(1, imeCounter)
        ..writeVarintField(2, fieldCounter)
        ..writeMessageField(3, (editInfo) {
          editInfo.writeMessageField(1, (commit) {
            commit
              ..writeStringField(1, text)
              ..writeVarintField(2, 1);
          });
        });
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildAppLinkLaunch(String uri) {
    final w = ProtobufWriter();
    w.writeMessageField(90, (sub) {
      sub.writeStringField(1, uri);
    });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }
}

/// 构造 Polo 配对协议报文（端口 6467）
abstract final class PoloMessageBuilder {
  static Uint8List buildPairingRequest({
    required String serviceName,
    String clientName = '糖葫芦遥控器',
  }) {
    final w = ProtobufWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, 200)
      ..writeMessageField(10, (sub) {
        sub
          ..writeStringField(1, serviceName)
          ..writeStringField(2, clientName);
      });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildOptions() {
    final w = ProtobufWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, 200)
      ..writeMessageField(20, (opts) {
        opts
          ..writeMessageField(1, (enc) {
            enc
              ..writeVarintField(1, 3) // hexadecimal
              ..writeVarintField(2, 6);
          })
          ..writeVarintField(3, 1); // input role
      });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildConfiguration() {
    final w = ProtobufWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, 200)
      ..writeMessageField(30, (cfg) {
        cfg
          ..writeMessageField(1, (enc) {
            enc
              ..writeVarintField(1, 3)
              ..writeVarintField(2, 6);
          })
          ..writeVarintField(2, 1);
      });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }

  static Uint8List buildSecret(Uint8List secretBytes) {
    final w = ProtobufWriter()
      ..writeVarintField(1, 2)
      ..writeVarintField(2, 200)
      ..writeMessageField(40, (sub) {
        sub.writeBytesField(1, secretBytes);
      });
    return ProtobufCodec.wrapLengthPrefixed(w.toBytes());
  }
}
