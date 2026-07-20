import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:novel_reader/models/book.dart';
import 'package:novel_reader/providers/bookshelf_provider.dart';
import 'package:novel_reader/repositories/book_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('resumes a TXT parse left in parsing state after restart', () async {
    SharedPreferences.setMockInitialValues({});
    final directory = await Directory.systemTemp.createTemp(
      'resume-parsing-test-',
    );
    final file = File('${directory.path}${Platform.pathSeparator}book.txt');
    await file.writeAsString('Chapter 1\nRecovered content.\n');
    final database = AppDatabase(NativeDatabase.memory());
    final repository = BookRepository(database);
    await repository.insertBook(
      Book(
        id: 'interrupted-book',
        name: 'Interrupted book',
        filePath: file.path,
        fileSize: await file.length(),
        progress: 0,
        scrollOffset: 0,
        createdAt: DateTime(2026, 7, 20),
        coverIndex: 1,
        parseStatus: BookParseStatus.parsing,
      ),
    );
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );

    try {
      await container.read(bookshelfControllerProvider.future);
      Book? recovered;
      for (var attempt = 0; attempt < 100; attempt++) {
        recovered = await repository.getBook('interrupted-book');
        if (recovered?.parseStatus == BookParseStatus.ready) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(recovered?.parseStatus, BookParseStatus.ready);
      expect(recovered?.totalChapters, 1);
      expect(await repository.loadChapters('interrupted-book'), hasLength(1));
    } finally {
      container.dispose();
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
