import 'dart:convert';
import 'dart:typed_data';

/// HAP TLV8 编解码器（移植自 `TLV8.swift`，用于 Apple TV Companion 配对帧）
enum TLV8Tag {
  method(0x00),
  identifier(0x01),
  salt(0x02),
  publicKey(0x03),
  proof(0x04),
  encryptedData(0x05),
  state(0x06),
  error(0x07),
  retryDelay(0x08),
  certificate(0x09),
  signature(0x0A),
  permissions(0x0B),
  fragmentData(0x0C),
  fragmentLast(0x0D),
  sessionId(0x0E),
  name(0x11),
  separator(0xFF);

  const TLV8Tag(this.value);
  final int value;
}

class TLV8Codec {
  static Uint8List encode(List<(int, Uint8List)> entries) {
    final out = BytesBuilder(copy: false);
    for (final (tag, value) in entries) {
      if (value.isEmpty) {
        out
          ..addByte(tag)
          ..addByte(0);
        continue;
      }
      var offset = 0;
      while (offset < value.length) {
        final chunkLen = (value.length - offset) > 255
            ? 255
            : (value.length - offset);
        out
          ..addByte(tag)
          ..addByte(chunkLen)
          ..add(Uint8List.sublistView(value, offset, offset + chunkLen));
        offset += chunkLen;
      }
    }
    return out.toBytes();
  }

  static Map<int, Uint8List> decode(Uint8List data) {
    final map = <int, BytesBuilder>{};
    var i = 0;
    while (i < data.length) {
      if (i + 1 >= data.length) {
        throw const FormatException('Truncated TLV8 header');
      }
      final tag = data[i++];
      final len = data[i++];
      if (i + len > data.length) {
        throw FormatException('TLV8 value truncated for tag $tag');
      }
      final builder = map.putIfAbsent(tag, () => BytesBuilder(copy: false));
      builder.add(Uint8List.sublistView(data, i, i + len));
      i += len;
    }
    return map.map((k, v) => MapEntry(k, v.toBytes()));
  }
}

/// Companion 协议帧（1 字节 type + 3 字节大端长度 + payload，移植自 `CompanionFrame.swift`）
enum CompanionFrameType {
  psStart(0x03),
  psNext(0x04),
  pvStart(0x05),
  pvNext(0x06),
  eOpack(0x08);

  const CompanionFrameType(this.value);
  final int value;

  static CompanionFrameType? fromValue(int value) {
    for (final t in values) {
      if (t.value == value) return t;
    }
    return null;
  }
}

class CompanionFrame {
  const CompanionFrame({required this.type, required this.payload});

  static const int maxPayloadLength = 1 << 20;
  final CompanionFrameType type;
  final Uint8List payload;

  Uint8List encode() {
    final len = payload.length;
    final out = Uint8List(4 + len);
    out[0] = type.value;
    out[1] = (len >> 16) & 0xFF;
    out[2] = (len >> 8) & 0xFF;
    out[3] = len & 0xFF;
    out.setRange(4, 4 + len, payload);
    return out;
  }

  static CompanionFrame? read(List<int> buffer) {
    if (buffer.length < 4) return null;
    final typeByte = buffer[0];
    final payloadLen = (buffer[1] << 16) | (buffer[2] << 8) | buffer[3];
    if (payloadLen > maxPayloadLength) {
      throw FormatException('Companion frame payload oversize: $payloadLen');
    }
    if (buffer.length < 4 + payloadLen) return null;
    final payload = Uint8List.fromList(buffer.sublist(4, 4 + payloadLen));
    buffer.removeRange(0, 4 + payloadLen);
    final type = CompanionFrameType.fromValue(typeByte);
    if (type == null) return null;
    return CompanionFrame(type: type, payload: payload);
  }
}

/// 精简 OPACK 编解码器（移植自 `OPACK.swift`，用于 Apple TV Companion 报文）
class OpackCodec {
  static Uint8List pack(Object? value) {
    final out = BytesBuilder(copy: false);
    _packValue(value, out);
    return out.toBytes();
  }

  static void _packValue(Object? value, BytesBuilder out) {
    if (value == null) {
      out.addByte(0x04);
    } else if (value is bool) {
      out.addByte(value ? 0x01 : 0x02);
    } else if (value is int) {
      _encodeInt(value, out);
    } else if (value is String) {
      final bytes = utf8.encode(value);
      if (bytes.length <= 0x1F) {
        out
          ..addByte(0x40 + bytes.length)
          ..add(bytes);
      } else if (bytes.length <= 0xFF) {
        out
          ..addByte(0x61)
          ..addByte(bytes.length)
          ..add(bytes);
      } else {
        out
          ..addByte(0x62)
          ..addByte(bytes.length & 0xFF)
          ..addByte((bytes.length >> 8) & 0xFF)
          ..add(bytes);
      }
    } else if (value is Uint8List) {
      if (value.length <= 0x1F) {
        out
          ..addByte(0x70 + value.length)
          ..add(value);
      } else if (value.length <= 0xFF) {
        out
          ..addByte(0x91)
          ..addByte(value.length)
          ..add(value);
      } else {
        out
          ..addByte(0x92)
          ..addByte(value.length & 0xFF)
          ..addByte((value.length >> 8) & 0xFF)
          ..add(value);
      }
    } else if (value is Map<String, Object?>) {
      final keys = value.keys.toList()..sort();
      if (keys.length > 15) {
        throw ArgumentError('OPACK dict > 15 entries not supported');
      }
      out.addByte(0xE0 + keys.length);
      for (final k in keys) {
        _packValue(k, out);
        _packValue(value[k], out);
      }
    } else if (value is List<Object?>) {
      if (value.length > 15) {
        throw ArgumentError('OPACK array > 15 entries not supported');
      }
      out.addByte(0xD0 + value.length);
      for (final item in value) {
        _packValue(item, out);
      }
    } else {
      out.addByte(0x04);
    }
  }

  static void _encodeInt(int i, BytesBuilder out) {
    if (i >= 0) {
      if (i <= 0x27) {
        out.addByte(0x08 + i);
      } else if (i <= 0xFF) {
        out
          ..addByte(0x30)
          ..addByte(i);
      } else if (i <= 0xFFFF) {
        out
          ..addByte(0x31)
          ..addByte(i & 0xFF)
          ..addByte((i >> 8) & 0xFF);
      } else if (i <= 0xFFFFFFFF) {
        out
          ..addByte(0x32)
          ..addByte(i & 0xFF)
          ..addByte((i >> 8) & 0xFF)
          ..addByte((i >> 16) & 0xFF)
          ..addByte((i >> 24) & 0xFF);
      } else {
        out.addByte(0x33);
        for (var b = 0; b < 8; b++) {
          out.addByte((i >> (b * 8)) & 0xFF);
        }
      }
    } else {
      out.addByte(0x36);
      for (var b = 0; b < 8; b++) {
        out.addByte((i >> (b * 8)) & 0xFF);
      }
    }
  }

  static Object? unpack(Uint8List data) {
    final cursor = _Cursor(data);
    return _readValue(cursor);
  }

  static Object? _readValue(_Cursor c) {
    final tag = c.readByte();
    if (tag == 0x01) return true;
    if (tag == 0x02) return false;
    if (tag == 0x04) return null;
    if (tag >= 0x08 && tag <= 0x2F) return tag - 0x08;
    if (tag == 0x30) return c.readByte();
    if (tag == 0x31) return c.readLE(2);
    if (tag == 0x32) return c.readLE(4);
    if (tag == 0x33 || tag == 0x36) return c.readLE(8);
    if (tag >= 0x40 && tag <= 0x5F) return utf8.decode(c.readBytes(tag - 0x40));
    if (tag == 0x60 || tag == 0x61) return utf8.decode(c.readBytes(c.readByte()));
    if (tag == 0x62) return utf8.decode(c.readBytes(c.readLE(2)));
    if (tag >= 0x70 && tag <= 0x8F) return c.readBytes(tag - 0x70);
    if (tag == 0x90 || tag == 0x91) return c.readBytes(c.readByte());
    if (tag == 0x92) return c.readBytes(c.readLE(2));
    if (tag == 0x93) return c.readBytes(c.readLE(4));
    if (tag >= 0xD0 && tag <= 0xDF) {
      final count = tag - 0xD0;
      return List<Object?>.generate(count, (_) => _readValue(c));
    }
    if (tag >= 0xE0 && tag <= 0xEF) {
      final count = tag - 0xE0;
      final map = <String, Object?>{};
      for (var i = 0; i < count; i++) {
        final k = _readValue(c)?.toString() ?? '';
        map[k] = _readValue(c);
      }
      return map;
    }
    return null;
  }
}

class _Cursor {
  _Cursor(this.data);
  final Uint8List data;
  int offset = 0;

  int readByte() => data[offset++];

  int readLE(int count) {
    var result = 0;
    for (var i = 0; i < count; i++) {
      result |= data[offset++] << (i * 8);
    }
    return result;
  }

  Uint8List readBytes(int count) {
    final slice = Uint8List.fromList(data.sublist(offset, offset + count));
    offset += count;
    return slice;
  }
}
