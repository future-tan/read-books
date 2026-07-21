import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:novel_reader/models/book.dart';
import 'package:novel_reader/repositories/book_repository.dart';
import 'package:novel_reader/services/file_import_service.dart';

import '../helpers/epub_fixture.dart';

void main() {
  test(
    'stores EPUB metadata and chapters, then deletes every artifact',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'epub-repository-test-',
      );
      final documents = Directory(
        '${directory.path}${Platform.pathSeparator}documents',
      );
      await documents.create();
      final source = File(
        '${directory.path}${Platform.pathSeparator}fixture.epub',
      );
      await source.writeAsBytes(buildEpubFixture());
      final database = AppDatabase(NativeDatabase.memory());
      final repository = BookRepository(database);
      final importService = FileImportService(
        documentsDirectoryProvider: () async => documents,
      );

      try {
        final prepared = await importService.prepareImport(
          sourcePath: source.path,
          existingBooks: const <Book>[],
        );
        await repository.insertEpubBook(prepared.book, prepared.chapters);

        final stored = await repository.getBook(prepared.book.id);
        final chapters = await repository.loadChapters(prepared.book.id);
        expect(stored, isNotNull);
        expect(stored!.fileType, BookFileType.epub);
        expect(stored.author, '测试作者');
        expect(stored.coverPath, isNotNull);
        expect(stored.fileHash, hasLength(64));
        expect(chapters, hasLength(3));
        expect(chapters.first.sourceHref, 'chapter1.xhtml');
        expect(await File(stored.filePath).exists(), isTrue);
        expect(await File(stored.coverPath!).exists(), isTrue);

        final bookDirectory = File(stored.filePath).parent;
        await repository.deleteBook(stored);

        expect(await repository.getBook(stored.id), isNull);
        expect(await repository.loadChapters(stored.id), isEmpty);
        expect(await bookDirectory.exists(), isFalse);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
