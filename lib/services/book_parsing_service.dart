import 'dart:collection';
import 'dart:io';
import 'dart:isolate';

import '../models/chapter.dart';
import 'chapter_parser.dart';
import 'text_encoding_service.dart';
import 'txt_reader_service.dart';

class BookParseResult {
  const BookParseResult({
    required this.encoding,
    required this.totalCharacters,
    required this.chapters,
  });

  final TextEncoding encoding;
  final int totalCharacters;
  final List<ParsedChapter> chapters;
}

class BookParsingService {
  // 仅保留当前章节和相邻章节，避免阅读过程中缓存持续增长。
  static const maximumCachedChapters = 3;

  final LinkedHashMap<_ChapterCacheKey, Future<List<String>>> _chapterCache =
      LinkedHashMap();

  Future<BookParseResult> parse(
    String filePath, {
    TextEncoding forcedEncoding = TextEncoding.unknown,
  }) {
    _chapterCache.removeWhere((key, value) => key.filePath == filePath);
    return Isolate.run(() async {
      final bytes = await File(filePath).readAsBytes();
      final decoded = decodeTextBytes(bytes, forcedEncoding: forcedEncoding);
      await _writeUtf16Cache(filePath, decoded.text);
      return BookParseResult(
        encoding: decoded.encoding,
        totalCharacters: decoded.text.length,
        chapters: parseChapters(decoded.text),
      );
    });
  }

  Future<List<String>> loadChapter({
    required String filePath,
    required TextEncoding encoding,
    required int startOffset,
    required int endOffset,
  }) {
    final key = (
      filePath: filePath,
      encoding: encoding,
      startOffset: startOffset,
      endOffset: endOffset,
    );
    final existing = _chapterCache.remove(key);
    if (existing != null) {
      _chapterCache[key] = existing;
      return existing;
    }

    late final Future<List<String>> loading;
    loading = () async {
      try {
        final request = (
          filePath: filePath,
          encoding: encoding,
          startOffset: startOffset,
          endOffset: endOffset,
        );
        return await _runLoadChapterInIsolate(request);
      } on Object {
        if (identical(_chapterCache[key], loading)) {
          _chapterCache.remove(key);
        }
        rethrow;
      }
    }();
    _chapterCache[key] = loading;
    while (_chapterCache.length > maximumCachedChapters) {
      _chapterCache.remove(_chapterCache.keys.first);
    }
    return loading;
  }
}

Future<List<String>> _runLoadChapterInIsolate(_ChapterCacheKey request) {
  return Isolate.run(() => _loadChapterFromDisk(request));
}

Future<List<String>> _loadChapterFromDisk(_ChapterCacheKey request) async {
  final cache = File(_cachePath(request.filePath));
  if (await cache.exists()) {
    // UTF-16 缓存按字符偏移随机读取，切章时无需重新解码整本小说。
    final safeStart = request.startOffset.clamp(0, request.endOffset);
    final length = (request.endOffset - safeStart).clamp(0, request.endOffset);
    final handle = await cache.open();
    try {
      await handle.setPosition(safeStart * 2);
      final bytes = await handle.read(length * 2);
      final units = <int>[];
      for (var index = 0; index + 1 < bytes.length; index += 2) {
        units.add(bytes[index] | (bytes[index + 1] << 8));
      }
      return splitTextIntoChunks(String.fromCharCodes(units));
    } finally {
      await handle.close();
    }
  }
  final bytes = await File(request.filePath).readAsBytes();
  final decoded = decodeTextBytes(bytes, forcedEncoding: request.encoding).text;
  final safeStart = request.startOffset.clamp(0, decoded.length);
  final safeEnd = request.endOffset.clamp(safeStart, decoded.length);
  return splitTextIntoChunks(decoded.substring(safeStart, safeEnd));
}

typedef _ChapterCacheKey = ({
  String filePath,
  TextEncoding encoding,
  int startOffset,
  int endOffset,
});

String _cachePath(String filePath) => '$filePath.utf16cache';

Future<void> _writeUtf16Cache(String filePath, String text) async {
  final cache = File(_cachePath(filePath));
  final handle = await cache.open(mode: FileMode.write);
  try {
    const unitsPerWrite = 8192;
    for (var start = 0; start < text.length; start += unitsPerWrite) {
      final end = (start + unitsPerWrite).clamp(0, text.length);
      final bytes = <int>[];
      for (var index = start; index < end; index++) {
        final unit = text.codeUnitAt(index);
        bytes
          ..add(unit & 0xFF)
          ..add(unit >> 8);
      }
      await handle.writeFrom(bytes);
    }
    await handle.flush();
  } finally {
    await handle.close();
  }
}
