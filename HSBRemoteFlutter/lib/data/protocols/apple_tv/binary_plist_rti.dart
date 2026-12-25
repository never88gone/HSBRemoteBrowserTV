import 'dart:convert';
import 'dart:typed_data';

/// 极简二进制 Plist (`bplist00`) 写入器，支持 `0x8N` UID 类型（移植自 `BinaryPlist.swift`）
class BinaryPlistWriter {
  final List<_PlistObj> _objects = [];

  int addNull() => addString(r'$null');

  int addInt(int value) {
    if (value <= 0xFF) return _addRaw([0x10, value]);
    if (value <= 0xFFFF) return _addRaw([0x11, value >> 8, value & 0xFF]);
    return _addRaw([
      0x12,
      (value >> 24) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 8) & 0xFF,
      value & 0xFF,
    ]);
  }

  int addUid(int value) {
    if (value <= 0xFF) return _addRaw([0x80, value]);
    return _addRaw([0x81, (value >> 8) & 0xFF, value & 0xFF]);
  }

  int addString(String s) {
    final isAscii = s.runes.every((r) => r < 128);
    if (isAscii) {
      final bytes = utf8.encode(s);
      return _addRaw([..._lenPrefix(0x50, bytes.length), ...bytes]);
    }
    final units = s.codeUnits; // UTF-16
    final out = <int>[..._lenPrefix(0x60, units.length)];
    for (final u in units) {
      out
        ..add((u >> 8) & 0xFF)
        ..add(u & 0xFF);
    }
    return _addRaw(out);
  }

  int addData(Uint8List data) =>
      _addRaw([..._lenPrefix(0x40, data.length), ...data]);

  int addArray(List<int> refs) {
    _objects.add(_PlistObj.array(refs));
    return _objects.length - 1;
  }

  int addDict(List<(int, int)> kvPairs) {
    _objects.add(
      _PlistObj.dict(
        kvPairs.map((e) => e.$1).toList(),
        kvPairs.map((e) => e.$2).toList(),
      ),
    );
    return _objects.length - 1;
  }

  int _addRaw(List<int> bytes) {
    _objects.add(_PlistObj.raw(bytes));
    return _objects.length - 1;
  }

  Uint8List build(int topObject) {
    final refSize = _objects.length <= 0xFF ? 1 : 2;
    final body = BytesBuilder(copy: false);
    final offsets = <int>[];
    const headerLen = 8;

    for (final obj in _objects) {
      offsets.add(headerLen + body.length);
      switch (obj.kind) {
        case _ObjKind.raw:
          body.add(obj.raw!);
        case _ObjKind.array:
          body.add(_lenPrefix(0xA0, obj.refs!.length));
          for (final r in obj.refs!) {
            body.add(_refBytes(r, refSize));
          }
        case _ObjKind.dict:
          body.add(_lenPrefix(0xD0, obj.keys!.length));
          for (final k in obj.keys!) {
            body.add(_refBytes(k, refSize));
          }
          for (final v in obj.refs!) {
            body.add(_refBytes(v, refSize));
          }
      }
    }

    final offsetTableStart = headerLen + body.length;
    final offsetIntSize = offsetTableStart <= 0xFF
        ? 1
        : (offsetTableStart <= 0xFFFF ? 2 : 4);
    final offsetTable = BytesBuilder(copy: false);
    for (final off in offsets) {
      offsetTable.add(_refBytes(off, offsetIntSize));
    }

    final trailer = Uint8List(32);
    trailer[6] = offsetIntSize;
    trailer[7] = refSize;
    final bd = ByteData.view(trailer.buffer);
    bd.setUint64(8, _objects.length, Endian.big);
    bd.setUint64(16, topObject, Endian.big);
    bd.setUint64(24, offsetTableStart, Endian.big);

    final out = BytesBuilder(copy: false)
      ..add(ascii.encode('bplist00'))
      ..add(body.toBytes())
      ..add(offsetTable.toBytes())
      ..add(trailer);
    return out.toBytes();
  }

  List<int> _lenPrefix(int tag, int count) {
    if (count < 0x0F) return [tag | count];
    final lenInt = count <= 0xFF
        ? [0x10, count]
        : (count <= 0xFFFF
              ? [0x11, count >> 8, count & 0xFF]
              : [
                  0x12,
                  (count >> 24) & 0xFF,
                  (count >> 16) & 0xFF,
                  (count >> 8) & 0xFF,
                  count & 0xFF,
                ]);
    return [tag | 0x0F, ...lenInt];
  }

  List<int> _refBytes(int value, int size) {
    final out = List<int>.filled(size, 0);
    for (var i = size - 1; i >= 0; i--) {
      out[i] = value & 0xFF;
      value >>= 8;
    }
    return out;
  }
}

enum _ObjKind { raw, array, dict }

class _PlistObj {
  _PlistObj.raw(this.raw) : kind = _ObjKind.raw, keys = null, refs = null;
  _PlistObj.array(this.refs) : kind = _ObjKind.array, raw = null, keys = null;
  _PlistObj.dict(this.keys, this.refs) : kind = _ObjKind.dict, raw = null;

  final _ObjKind kind;
  final List<int>? raw;
  final List<int>? keys;
  final List<int>? refs;
}

/// Companion `_tiC` RTIKeyedArchiver 载荷构建器（移植自 `RTITextOperations.swift`）
abstract final class RtiTextOperations {
  static Uint8List inputPayload({
    required Uint8List sessionUuid,
    required String text,
  }) {
    final w = BinaryPlistWriter();
    final skClass = w.addString(r'$class');
    final skClassname = w.addString(r'$classname');
    final skClasses = w.addString(r'$classes');
    final skKbOut = w.addString('keyboardOutput');
    final skTargetUuid = w.addString('targetSessionUUID');
    final skInsertText = w.addString('insertionText');
    final skUuidBytes = w.addString('NS.uuidbytes');

    final obj3Text = w.addString(text);
    final sTikb = w.addString('TIKeyboardOutput');
    final sNsObj = w.addString('NSObject');
    final obj4TikbCls = w.addDict([
      (skClassname, sTikb),
      (skClasses, w.addArray([sTikb, sNsObj])),
    ]);
    final oUuidData = w.addData(sessionUuid);
    final sNsUuid = w.addString('NSUUID');
    final obj6NsUuidCls = w.addDict([
      (skClassname, sNsUuid),
      (skClasses, w.addArray([sNsUuid, sNsObj])),
    ]);
    final obj5NsUuidInst = w.addDict([
      (skUuidBytes, oUuidData),
      (skClass, w.addUid(6)),
    ]);
    final sRti = w.addString('RTITextOperations');
    final obj7RtiCls = w.addDict([
      (skClassname, sRti),
      (skClasses, w.addArray([sRti, sNsObj])),
    ]);
    final obj2TikbInst = w.addDict([
      (skInsertText, w.addUid(3)),
      (skClass, w.addUid(4)),
    ]);
    final obj1RtiInst = w.addDict([
      (skKbOut, w.addUid(2)),
      (skTargetUuid, w.addUid(5)),
      (skClass, w.addUid(7)),
    ]);
    final objsArray = w.addArray([
      w.addNull(),
      obj1RtiInst,
      obj2TikbInst,
      obj3Text,
      obj4TikbCls,
      obj5NsUuidInst,
      obj6NsUuidCls,
      obj7RtiCls,
    ]);
    final top = w.addDict([(w.addString('textOperations'), w.addUid(1))]);
    final root = w.addDict([
      (w.addString(r'$version'), w.addInt(100000)),
      (w.addString(r'$archiver'), w.addString('RTIKeyedArchiver')),
      (w.addString(r'$top'), top),
      (w.addString(r'$objects'), objsArray),
    ]);
    return w.build(root);
  }

  static Uint8List assertPayload({
    required Uint8List sessionUuid,
    required String text,
  }) {
    final w = BinaryPlistWriter();
    final skClass = w.addString(r'$class');
    final skClassname = w.addString(r'$classname');
    final skClasses = w.addString(r'$classes');
    final skKbOut = w.addString('keyboardOutput');
    final skTargetUuid = w.addString('targetSessionUUID');
    final skTextAssert = w.addString('textToAssert');
    final skUuidBytes = w.addString('NS.uuidbytes');

    final obj4Text = w.addString(text);
    final sTikb = w.addString('TIKeyboardOutput');
    final sNsObj = w.addString('NSObject');
    final obj3TikbCls = w.addDict([
      (skClassname, sTikb),
      (skClasses, w.addArray([sTikb, sNsObj])),
    ]);
    final oUuidData = w.addData(sessionUuid);
    final sNsUuid = w.addString('NSUUID');
    final obj6NsUuidCls = w.addDict([
      (skClassname, sNsUuid),
      (skClasses, w.addArray([sNsUuid, sNsObj])),
    ]);
    final obj5NsUuidInst = w.addDict([
      (skUuidBytes, oUuidData),
      (skClass, w.addUid(6)),
    ]);
    final sRti = w.addString('RTITextOperations');
    final obj7RtiCls = w.addDict([
      (skClassname, sRti),
      (skClasses, w.addArray([sRti, sNsObj])),
    ]);
    final obj2TikbInst = w.addDict([(skClass, w.addUid(3))]);
    final obj1RtiInst = w.addDict([
      (skKbOut, w.addUid(2)),
      (skTargetUuid, w.addUid(5)),
      (skTextAssert, w.addUid(4)),
      (skClass, w.addUid(7)),
    ]);
    final objsArray = w.addArray([
      w.addNull(),
      obj1RtiInst,
      obj2TikbInst,
      obj3TikbCls,
      obj4Text,
      obj5NsUuidInst,
      obj6NsUuidCls,
      obj7RtiCls,
    ]);
    final top = w.addDict([(w.addString('textOperations'), w.addUid(1))]);
    final root = w.addDict([
      (w.addString(r'$version'), w.addInt(100000)),
      (w.addString(r'$archiver'), w.addString('RTIKeyedArchiver')),
      (w.addString(r'$top'), top),
      (w.addString(r'$objects'), objsArray),
    ]);
    return w.build(root);
  }
}
