import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/services/book_parsing_service.dart';

void main() {
  test(
    'parses once then reads one chapter from the random-access cache',
    () async {
      final directory = await Directory.systemTemp.createTemp('novel-reader-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}${Platform.pathSeparator}book.txt');
      const first = '第一章 入城\n这是第一章正文。\n';
      const second = '第二章 风起\n这是第二章正文。';
      await file.writeAsString('$first$second');
      final service = BookParsingService();

      final result = await service.parse(file.path);
      final chapter = result.chapters.last;
      final chunks = await service.loadChapter(
        filePath: file.path,
        encoding: result.encoding,
        startOffset: chapter.startOffset,
        endOffset: chapter.endOffset,
      );

      expect(result.chapters, hasLength(2));
      expect(File('${file.path}.utf16cache').existsSync(), isTrue);
      expect(chunks.join(), second);
      expect(chunks.join(), isNot(contains('第一章')));
    },
  );
}
