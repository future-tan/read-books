import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/models/book.dart';
import 'package:novel_reader/services/file_import_service.dart';

import '../helpers/epub_fixture.dart';

void main() {
  late Directory directory;
  late Directory documents;
  late File source;
  late FileImportService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-import-test-');
    documents = Directory(
      '${directory.path}${Platform.pathSeparator}documents',
    );
    await documents.create();
    source = File('${directory.path}${Platform.pathSeparator}source.epub');
    await source.writeAsBytes(buildEpubFixture());
    service = FileImportService(
      documentsDirectoryProvider: () async => documents,
    );
  });

  tearDown(() => directory.delete(recursive: true));

  test('rejects a duplicate EPUB by SHA-256 hash', () async {
    final first = await service.prepareImport(
      sourcePath: source.path,
      existingBooks: const [],
    );

    await expectLater(
      service.prepareImport(
        sourcePath: source.path,
        existingBooks: [first.book],
      ),
      throwsA(
        isA<ImportException>().having(
          (error) => error.message,
          'message',
          '该文件已经导入。',
        ),
      ),
    );
    await service.rollback(first);
  });

  test('removes copied files when EPUB parsing fails', () async {
    await source.writeAsString('not an epub archive');

    await expectLater(
      service.prepareImport(
        sourcePath: source.path,
        existingBooks: const <Book>[],
      ),
      throwsA(
        isA<ImportException>().having(
          (error) => error.message,
          'message',
          '该 EPUB 文件可能已损坏，无法导入。',
        ),
      ),
    );

    final booksDirectory = Directory(
      '${documents.path}${Platform.pathSeparator}books',
    );
    expect(await booksDirectory.list().toList(), isEmpty);
  });

  test('shows a safe message for unsupported encrypted content', () async {
    await source.writeAsBytes(
      buildEpubFixture(
        encryptionAlgorithm: 'http://www.w3.org/2001/04/xmlenc#aes256-cbc',
      ),
    );

    await expectLater(
      service.prepareImport(
        sourcePath: source.path,
        existingBooks: const <Book>[],
      ),
      throwsA(
        isA<ImportException>().having(
          (error) => error.message,
          'message',
          '该 EPUB 可能包含当前版本不支持的加密内容。',
        ),
      ),
    );
  });
}
