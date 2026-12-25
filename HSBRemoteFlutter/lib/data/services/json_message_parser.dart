import 'dart:typed_data';

/// 独立健壮的 JSON 括号平衡拆包粘包解析器（移植自 `HSBJSONMessageParser.swift`）
/// 支持处理 TCP 字节流中的粘包、断包、字符串内嵌套括号转义与前导/包间乱码自愈。
class HSBJsonMessageParser {
  HSBJsonMessageParser({
    this.maxBufferSize = defaultMaxBufferSize,
    this.maxDepth = defaultMaxDepth,
  });

  static const int defaultMaxBufferSize = 2 * 1024 * 1024;
  static const int defaultMaxDepth = 128;

  static const int _byteBraceOpen = 0x7B; // {
  static const int _byteBraceClose = 0x7D; // }
  static const int _byteBracketOpen = 0x5B; // [
  static const int _byteBracketClose = 0x5D; // ]
  static const int _byteQuote = 0x22; // "
  static const int _byteBackslash = 0x5C; // \

  final int maxBufferSize;
  final int maxDepth;
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  int get pendingByteCount => _buffer.length;

  void reset() {
    _buffer.clear();
  }

  List<Uint8List> append(Uint8List data) {
    if (data.isEmpty) return const [];
    _buffer.add(data);

    final bytes = _buffer.takeBytes();
    final extraction = extractMessages(bytes, maxDepth: maxDepth);

    if (bytes.length > maxBufferSize && extraction.messages.isEmpty) {
      // 缓冲区超限且无法提取任何有效 JSON，熔断重置防止 OOM
      return const [];
    }

    if (extraction.remaining.isNotEmpty) {
      _buffer.add(extraction.remaining);
    }
    return extraction.messages;
  }

  static ({List<Uint8List> messages, Uint8List remaining}) extractMessages(
    Uint8List buffer, {
    int maxDepth = defaultMaxDepth,
  }) {
    if (buffer.isEmpty) {
      return (messages: const [], remaining: Uint8List(0));
    }

    final messages = <Uint8List>[];
    final bracketStack = <int>[];
    int? startIndex;
    int consumedIndex = 0;
    bool inString = false;
    bool escaped = false;

    var i = 0;
    final length = buffer.length;
    while (i < length) {
      final byte = buffer[i];

      if (startIndex == null) {
        if (byte == _byteBraceOpen) {
          startIndex = i;
          bracketStack
            ..clear()
            ..add(_byteBraceClose);
          inString = false;
          escaped = false;
        } else if (byte == _byteBracketOpen) {
          startIndex = i;
          bracketStack
            ..clear()
            ..add(_byteBracketClose);
          inString = false;
          escaped = false;
        } else {
          consumedIndex = i + 1;
        }
        i++;
        continue;
      }

      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (byte == _byteBackslash) {
          escaped = true;
        } else if (byte == _byteQuote) {
          inString = false;
        }
        i++;
        continue;
      }

      if (byte == _byteQuote) {
        inString = true;
      } else if (byte == _byteBraceOpen) {
        if (bracketStack.length >= maxDepth) {
          consumedIndex = startIndex + 1;
          i = startIndex + 1;
          startIndex = null;
          bracketStack.clear();
          inString = false;
          escaped = false;
          continue;
        }
        bracketStack.add(_byteBraceClose);
      } else if (byte == _byteBracketOpen) {
        if (bracketStack.length >= maxDepth) {
          consumedIndex = startIndex + 1;
          i = startIndex + 1;
          startIndex = null;
          bracketStack.clear();
          inString = false;
          escaped = false;
          continue;
        }
        bracketStack.add(_byteBracketClose);
      } else if (byte == _byteBraceClose || byte == _byteBracketClose) {
        if (bracketStack.isNotEmpty && bracketStack.last == byte) {
          bracketStack.removeLast();
          if (bracketStack.isEmpty) {
            messages.add(Uint8List.fromList(buffer.sublist(startIndex, i + 1)));
            consumedIndex = i + 1;
            startIndex = null;
          }
        } else {
          // 括号错配，回退到 startIndex + 1 自愈
          consumedIndex = startIndex + 1;
          i = startIndex + 1;
          startIndex = null;
          bracketStack.clear();
          inString = false;
          escaped = false;
          continue;
        }
      }

      i++;
    }

    final Uint8List remaining;
    if (consumedIndex >= length) {
      remaining = Uint8List(0);
    } else if (consumedIndex > 0) {
      remaining = Uint8List.fromList(buffer.sublist(consumedIndex));
    } else {
      remaining = Uint8List.fromList(buffer);
    }

    return (messages: messages, remaining: remaining);
  }
}
