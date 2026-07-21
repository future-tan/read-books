import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/services/epub_import_service.dart';

import '../helpers/epub_fixture.dart';

void main() {
  late Directory directory;
  late EpubImportService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-parser-test-');
    service = EpubImportService();
  });

  tearDown(() => directory.delete(recursive: true));

  Future<File> fixture({
    String? title = '测试 EPUB',
    String? author = '测试作者',
    bool includeCover = true,
    bool corruptCover = false,
    bool emptyNavigation = false,
  }) async {
    final file = File('${directory.path}${Platform.pathSeparator}fixture.epub');
    await file.writeAsBytes(
      buildEpubFixture(
        title: title,
        author: author,
        includeCover: includeCover,
        corruptCover: corruptCover,
        emptyNavigation: emptyNavigation,
      ),
    );
    return file;
  }

  test('converts EPUB metadata and cover', () async {
    final file = await fixture();

    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: 'fallback',
    );

    expect(result.title, '测试 EPUB');
    expect(result.author, '测试作者');
    expect(result.description, '用于测试导入流程');
    expect(result.language, 'zh-CN');
    expect(result.coverJpeg, isNotNull);
    expect(result.coverJpeg, isNotEmpty);
  });

  test('flattens the EPUB table of contents in source order', () async {
    final file = await fixture();
    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: 'fallback',
    );

    expect(result.chapters.map((chapter) => chapter.title), [
      '第一章',
      '第一节',
      '第二章',
    ]);
    expect(result.chapters.map((chapter) => chapter.chapterIndex), [0, 1, 2]);
    expect(result.chapters.first.sourceHref, 'chapter1.xhtml');
    expect(result.chapters.every((chapter) => chapter.epubCfi == null), isTrue);
  });

  test(
    'uses the unknown-author fallback when creator metadata is missing',
    () async {
      final file = await fixture(author: null);
      final result = await service.parse(
        filePath: file.path,
        fallbackTitle: 'fallback',
      );

      expect(result.author, '未知作者');
    },
  );

  test('uses the selected filename when title metadata is missing', () async {
    final file = await fixture(title: null);
    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: '文件名标题',
    );

    expect(result.title, '文件名标题');
  });

  test('keeps cover empty when the EPUB has no cover', () async {
    final file = await fixture(includeCover: false);
    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: 'fallback',
    );

    expect(result.coverJpeg, isNull);
  });

  test('ignores a corrupt cover without rejecting the EPUB', () async {
    final file = await fixture(corruptCover: true);
    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: 'fallback',
    );

    expect(result.coverJpeg, isNull);
    expect(result.chapters, isNotEmpty);
  });

  test('falls back to spine order when navigation is empty', () async {
    final file = await fixture(emptyNavigation: true);
    final result = await service.parse(
      filePath: file.path,
      fallbackTitle: 'fallback',
    );

    expect(result.chapters.map((chapter) => chapter.sourceHref), [
      'chapter1.xhtml',
      'chapter2.xhtml',
    ]);
  });
}
