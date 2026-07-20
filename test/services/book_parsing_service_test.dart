import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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

  test(
    'parses a 50MB TXT in an isolate without blocking the UI event loop',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'novel-reader-large-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}${Platform.pathSeparator}large.txt');
      final block = Uint8List(1024 * 1024);
      for (var index = 0; index < block.length; index++) {
        block[index] = index % 80 == 79 ? 0x0A : 0x61;
      }
      final handle = await file.open(mode: FileMode.write);
      try {
        for (var index = 0; index < 50; index++) {
          await handle.writeFrom(block);
        }
        await handle.flush();
      } finally {
        await handle.close();
      }

      final service = BookParsingService();
      final heartbeat = Completer<void>();
      final parsing = service.parse(file.path);
      Timer.run(heartbeat.complete);

      await heartbeat.future.timeout(const Duration(seconds: 1));
      final result = await parsing;

      expect(await file.length(), 50 * 1024 * 1024);
      expect(result.totalCharacters, 50 * 1024 * 1024);
      expect(result.chapters, hasLength(1));
      expect(result.chapters.single.title, '正文');
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
