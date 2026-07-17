import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

const defaultTextChunkSize = 4800;
const _maximumTextChunkSize = 6400;

/// Splits a novel into moderately sized render units while preferring paragraph
/// boundaries. Only the visible units are laid out by ListView, which avoids a
/// single multi-megabyte RenderParagraph blocking the UI thread.
List<String> splitTextIntoChunks(
  String content, {
  int targetSize = defaultTextChunkSize,
}) {
  if (content.isEmpty) return const [];

  final chunks = <String>[];
  var start = 0;
  while (start < content.length) {
    final preferredEnd = start + targetSize < content.length
        ? start + targetSize
        : content.length;
    if (preferredEnd == content.length) {
      chunks.add(content.substring(start));
      break;
    }

    final forwardBreak = content.indexOf('\n', preferredEnd);
    final backwardBreak = content.lastIndexOf('\n', preferredEnd);
    int end;
    if (forwardBreak >= 0 && forwardBreak - start <= _maximumTextChunkSize) {
      end = forwardBreak + 1;
    } else if (backwardBreak > start + (targetSize ~/ 2)) {
      end = backwardBreak + 1;
    } else {
      end = preferredEnd;
      if (end < content.length && _isLowSurrogate(content.codeUnitAt(end))) {
        end -= 1;
      }
    }

    chunks.add(content.substring(start, end));
    start = end;
  }
  return chunks;
}

bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

class TxtReaderService {
  Future<List<String>> loadChunks(String filePath) {
    return Isolate.run(() async {
      var content = await File(filePath).readAsString(encoding: utf8);
      if (content.startsWith('\uFEFF')) content = content.substring(1);
      return splitTextIntoChunks(content);
    });
  }

  Future<int> validateUtf8File(String filePath) {
    return Isolate.run(() async {
      final bytes = await File(filePath).readAsBytes();
      utf8.decode(bytes, allowMalformed: false);
      return bytes.length;
    });
  }
}
