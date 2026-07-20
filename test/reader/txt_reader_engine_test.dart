import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:novel_reader/models/book.dart';
import 'package:novel_reader/models/chapter.dart';
import 'package:novel_reader/models/reader_location.dart';
import 'package:novel_reader/models/reader_settings.dart';
import 'package:novel_reader/reader/txt_reader_engine.dart';
import 'package:novel_reader/repositories/book_repository.dart';
import 'package:novel_reader/services/book_parsing_service.dart';
import 'package:novel_reader/services/reader_settings_service.dart';
import 'package:novel_reader/services/text_encoding_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('opens, navigates, saves, and restores a TXT reading session', () async {
    SharedPreferences.setMockInitialValues({});
    final directory = await Directory.systemTemp.createTemp('txt-engine-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}${Platform.pathSeparator}book.txt');
    const first = 'Chapter 1\nFirst chapter content.\n';
    const second = 'Chapter 2\nSecond chapter content.\n';
    await file.writeAsString('$first$second');

    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = BookRepository(database);
    final parsingService = BookParsingService();
    final settingsService = ReaderSettingsService();
    final book = Book(
      id: 'txt-1',
      name: 'Test book',
      filePath: file.path,
      fileSize: await file.length(),
      progress: 0,
      scrollOffset: 0,
      createdAt: DateTime(2026, 7, 20),
      coverIndex: 1,
      encoding: TextEncoding.utf8.id,
      totalCharacters: first.length + second.length,
      totalChapters: 2,
      parseStatus: BookParseStatus.ready,
    );
    await repository.insertBook(book);
    await repository.saveParseResult(
      book.id,
      BookParseResult(
        encoding: TextEncoding.utf8,
        totalCharacters: first.length + second.length,
        chapters: [
          ParsedChapter(
            chapterIndex: 0,
            title: 'Chapter 1',
            startOffset: 0,
            endOffset: first.length,
          ),
          ParsedChapter(
            chapterIndex: 1,
            title: 'Chapter 2',
            startOffset: first.length,
            endOffset: first.length + second.length,
          ),
        ],
      ),
    );

    TxtReaderEngine createEngine() => TxtReaderEngine(
      bookRepository: repository,
      parsingService: parsingService,
      settingsService: settingsService,
    );

    final engine = createEngine();
    await engine.open(book);
    final chapters = await engine.getChapters();
    expect(chapters, hasLength(2));
    expect(chapters.first.title, 'Chapter 1');
    expect((await engine.loadCurrentChapterContent()).join(), first);

    await engine.goToChapter(chapters.last.id);
    expect((await engine.getCurrentLocation()).chapterIndex, 1);
    expect((await engine.loadCurrentChapterContent()).join(), second);

    final savedOffset = first.length + 8;
    await engine.saveLocation(
      ReaderLocation(
        bookId: book.id,
        chapterId: chapters.last.id,
        chapterIndex: 1,
        characterOffset: savedOffset,
        chapterProgress: 8 / second.length,
        bookProgress: savedOffset / (first.length + second.length),
        scrollOffset: 42,
      ),
    );
    final persisted = await repository.loadProgress(book.id);
    expect(persisted.chapterIndex, 1);
    expect(persisted.characterOffset, savedOffset);
    expect(persisted.scrollOffset, 42);
    await engine.close();

    final restoredEngine = createEngine();
    await restoredEngine.open(book);
    final restored = await restoredEngine.getCurrentLocation();
    expect(restored.chapterIndex, 1);
    expect(restored.characterOffset, savedOffset);

    const settings = ReaderSettings(fontSize: 24, isNightMode: true);
    await restoredEngine.updateSettings(settings);
    expect((await settingsService.load()).fontSize, 24);
    expect((await settingsService.load()).isNightMode, isTrue);
    expect(
      () => restoredEngine.search('chapter'),
      throwsA(isA<UnsupportedError>()),
    );
    await restoredEngine.close();
  });
}
