import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:novel_reader/repositories/book_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'migrates books_v1 to Drift and removes legacy JSON after success',
    () async {
      final createdAt = DateTime(2026, 7, 1);
      final lastReadAt = DateTime(2026, 7, 16, 22, 8);
      SharedPreferences.setMockInitialValues({
        BookRepository.legacyBooksKey: jsonEncode([
          {
            'id': 'legacy-1',
            'name': '旧版小说',
            'filePath': '/books/legacy-1.txt',
            'fileSize': 8192,
            'progress': 0.37,
            'scrollOffset': 456.0,
            'createdAt': createdAt.toIso8601String(),
            'lastReadAt': lastReadAt.toIso8601String(),
            'coverIndex': 2,
          },
        ]),
      });
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = BookRepository(database);

      await repository.migrateLegacyBooks();

      final books = await repository.loadBooks();
      final progress = await repository.loadProgress('legacy-1');
      final preferences = await SharedPreferences.getInstance();
      expect(books, hasLength(1));
      expect(books.single.name, '旧版小说');
      expect(books.single.parseStatus.name, 'pending');
      expect(books.single.fileType.name, 'txt');
      expect(progress.bookProgress, 0.37);
      expect(progress.scrollOffset, 456);
      expect(preferences.containsKey(BookRepository.legacyBooksKey), isFalse);
    },
  );
}
