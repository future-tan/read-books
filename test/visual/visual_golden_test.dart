import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/app/theme.dart';
import 'package:novel_reader/models/book.dart';
import 'package:novel_reader/models/book_search_result.dart';
import 'package:novel_reader/models/reader_chapter.dart';
import 'package:novel_reader/models/reader_location.dart';
import 'package:novel_reader/models/reader_settings.dart';
import 'package:novel_reader/pages/bookshelf_page.dart';
import 'package:novel_reader/pages/reader_page.dart';
import 'package:novel_reader/providers/bookshelf_provider.dart';
import 'package:novel_reader/providers/reader_engine_provider.dart';
import 'package:novel_reader/reader/reader_engine.dart';
import 'package:novel_reader/widgets/app_bottom_navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 7, 17, 15, 30);
  final books = [
    _book('1', '长安十二时辰', 1, 0.62, now, author: '马伯庸'),
    _book(
      '2',
      '人间失格',
      2,
      0.24,
      now.subtract(const Duration(hours: 2)),
      author: '太宰治',
      fileType: BookFileType.epub,
    ),
    _book(
      '3',
      '雪中悍刀行',
      3,
      0.08,
      now.subtract(const Duration(days: 1)),
      author: '烽火戏诸侯',
    ),
    _book(
      '4',
      '月亮与六便士',
      4,
      0.41,
      now.subtract(const Duration(days: 3)),
      author: '毛姆',
    ),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('bookshelf mobile visual', (tester) async {
    await _setMobileViewport(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookshelfControllerProvider.overrideWith(
            () => _PreviewBookshelfController(books),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const _BookshelfPreviewShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('bookshelf-search'));
    expect(search, findsOneWidget);
    expect(
      find.ancestor(of: search, matching: find.byType(CustomScrollView)),
      findsNothing,
    );
    final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    final gridDelegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(gridDelegate.crossAxisCount, 3);

    await expectLater(
      find.byKey(const ValueKey('bookshelf-preview-shell')),
      matchesGoldenFile('goldens/bookshelf-mobile.png'),
    );
  });

  testWidgets('reader mobile visual eagerly renders a normal chapter', (
    tester,
  ) async {
    await _setMobileViewport(tester);
    final readerBook = books.first.copyWith(
      filePath: '/preview/reader.txt',
      progress: 0,
      encoding: 'utf-8',
      totalCharacters: 24000,
      totalChapters: 1,
      parseStatus: BookParseStatus.ready,
    );
    const chapter = ReaderChapter(
      id: '1',
      bookId: '1',
      index: 0,
      title: '第一章 长街夜雨',
      startOffset: 0,
      endOffset: 24000,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookshelfControllerProvider.overrideWith(
            () => _PreviewBookshelfController([readerBook]),
          ),
          readerEngineProvider.overrideWith(
            (ref, book) => _PreviewReaderEngine(
              book: book,
              chapters: const [chapter],
              chunks: List.filled(
                12,
                '雨落在长安城的青石板上，细密得像一层薄雾。檐角的灯笼被风吹得轻轻摇晃，光影在巷口缓慢移动。\n\n',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const ReaderPage(bookId: '1'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/reader-mobile.png'),
    );
  });
}

class _BookshelfPreviewShell extends StatelessWidget {
  const _BookshelfPreviewShell();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('bookshelf-preview-shell'),
      body: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: const BookshelfPage(),
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: 0,
        onSelected: (_) {},
      ),
    );
  }
}

Book _book(
  String id,
  String name,
  int coverIndex,
  double progress,
  DateTime lastReadAt, {
  String? author,
  BookFileType fileType = BookFileType.txt,
}) {
  return Book(
    id: id,
    name: name,
    filePath: '/preview/$id.txt',
    fileSize: 3 * 1024 * 1024,
    progress: progress,
    scrollOffset: 0,
    createdAt: DateTime(2026, 7, 1),
    lastReadAt: lastReadAt,
    coverIndex: coverIndex,
    author: author,
    fileType: fileType,
    totalChapters: 12,
    parseStatus: BookParseStatus.ready,
  );
}

Future<void> _setMobileViewport(WidgetTester tester) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1170, 2532);
  addTearDown(tester.view.reset);
}

class _PreviewBookshelfController extends BookshelfController {
  _PreviewBookshelfController(this.books);

  final List<Book> books;

  @override
  Future<List<Book>> build() async => books;
}

class _PreviewReaderEngine implements ReaderEngine {
  _PreviewReaderEngine({
    required this.book,
    required this.chapters,
    required this.chunks,
  }) : location = ReaderLocation(bookId: book.id, chapterId: chapters.first.id);

  final Book book;
  final List<ReaderChapter> chapters;
  final List<String> chunks;
  ReaderLocation location;

  @override
  Future<void> open(Book book) async {}

  @override
  Future<void> close() async {}

  @override
  Future<List<ReaderChapter>> getChapters() async => chapters;

  @override
  Future<void> goToChapter(String chapterId) async {
    final index = chapters.indexWhere((chapter) => chapter.id == chapterId);
    location = ReaderLocation(
      bookId: book.id,
      chapterId: chapterId,
      chapterIndex: index,
    );
  }

  @override
  Future<void> restoreLocation(ReaderLocation location) async {
    this.location = location;
  }

  @override
  Future<ReaderLocation> getCurrentLocation() async => location;

  @override
  Future<void> updateSettings(ReaderSettings settings) async {}

  @override
  Future<List<BookSearchResult>> search(String keyword) async => const [];

  @override
  Future<List<String>> loadCurrentChapterContent() async => chunks;

  @override
  Future<void> saveLocation(ReaderLocation location) async {
    this.location = location;
  }
}
