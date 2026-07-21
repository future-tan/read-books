import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../models/book.dart';
import '../models/chapter.dart';
import '../models/reading_progress.dart';
import '../repositories/book_repository.dart';
import '../services/book_parsing_service.dart';
import '../services/file_import_service.dart';
import '../services/text_encoding_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase.defaults();
  ref.onDispose(database.close);
  return database;
});

final bookRepositoryProvider = Provider(
  (ref) => BookRepository(ref.watch(appDatabaseProvider)),
);
final fileImportServiceProvider = Provider((ref) => FileImportService());
final bookParsingServiceProvider = Provider((ref) => BookParsingService());

final bookshelfControllerProvider =
    AsyncNotifierProvider<BookshelfController, List<Book>>(
      BookshelfController.new,
    );

final bookChaptersProvider = FutureProvider.family<List<BookChapter>, String>((
  ref,
  bookId,
) {
  return ref.watch(bookRepositoryProvider).loadChapters(bookId);
});

final readingProgressProvider = FutureProvider.family<ReadingProgress, String>((
  ref,
  bookId,
) {
  return ref.watch(bookRepositoryProvider).loadProgress(bookId);
});

typedef ChapterContentRequest = ({
  String filePath,
  String encoding,
  int chapterId,
  int startOffset,
  int endOffset,
});

final chapterContentProvider = FutureProvider.autoDispose
    .family<List<String>, ChapterContentRequest>((ref, request) {
      return ref
          .watch(bookParsingServiceProvider)
          .loadChapter(
            filePath: request.filePath,
            encoding: TextEncoding.fromId(request.encoding),
            startOffset: request.startOffset,
            endOffset: request.endOffset,
          );
    });

class BookshelfController extends AsyncNotifier<List<Book>> {
  @override
  Future<List<Book>> build() async {
    final repository = ref.read(bookRepositoryProvider);
    await repository.migrateLegacyBooks();
    final books = await repository.loadBooks();
    Future.microtask(() => _resumeIncompleteBooks(books));
    return books;
  }

  Future<void> importBook() async {
    final books = state.value ?? const <Book>[];
    final service = ref.read(fileImportServiceProvider);
    final prepared = await service.pickAndPrepare(books);
    final repository = ref.read(bookRepositoryProvider);
    try {
      if (prepared.book.fileType == BookFileType.epub) {
        await repository.insertEpubBook(prepared.book, prepared.chapters);
      } else {
        await repository.insertBook(prepared.book);
      }
    } on Object {
      await service.rollback(prepared);
      throw const ImportException('导入失败，请稍后重试。');
    }
    state = AsyncData([prepared.book, ...books]);
    if (prepared.book.fileType == BookFileType.txt) {
      await parseBook(prepared.book.id);
    }
  }

  Future<void> _resumeIncompleteBooks(List<Book> books) async {
    for (final book in books.where(
      (book) =>
          book.fileType == BookFileType.txt &&
          (book.parseStatus == BookParseStatus.pending ||
              book.parseStatus == BookParseStatus.parsing),
    )) {
      if (!ref.mounted) return;
      await parseBook(book.id);
    }
  }

  Future<void> parseBook(
    String bookId, {
    TextEncoding encoding = TextEncoding.unknown,
  }) async {
    final repository = ref.read(bookRepositoryProvider);
    final book = await repository.getBook(bookId);
    if (book == null || book.fileType != BookFileType.txt) return;
    final oldProgress = await repository.loadProgress(bookId);
    await repository.markParsing(bookId);
    await _reloadBooks();
    try {
      final result = await ref
          .read(bookParsingServiceProvider)
          .parse(book.filePath, forcedEncoding: encoding);
      await repository.saveParseResult(bookId, result);
      final chapters = await repository.loadChapters(bookId);
      if (chapters.isNotEmpty) {
        final targetOffset = oldProgress.bookProgress > 0
            ? (result.totalCharacters * oldProgress.bookProgress).round()
            : oldProgress.characterOffset;
        final chapter = chapters.firstWhere(
          (item) =>
              targetOffset >= item.startOffset && targetOffset < item.endOffset,
          orElse: () => chapters.last,
        );
        final within = (targetOffset - chapter.startOffset).clamp(
          0,
          chapter.length,
        );
        final chapterProgress = chapter.length == 0
            ? 0.0
            : within / chapter.length;
        await repository.saveProgress(
          ReadingProgress(
            bookId: bookId,
            chapterId: chapter.id,
            chapterIndex: chapter.chapterIndex,
            characterOffset: targetOffset.clamp(0, result.totalCharacters),
            chapterProgress: chapterProgress,
            bookProgress: result.totalCharacters == 0
                ? 0
                : targetOffset / result.totalCharacters,
            scrollOffset: 0,
            updatedAt: DateTime.now(),
          ),
        );
      }
      ref.invalidate(bookChaptersProvider(bookId));
      ref.invalidate(readingProgressProvider(bookId));
    } on Object catch (error) {
      await repository.markParseFailed(bookId, error);
    }
    await _reloadBooks();
  }

  Future<void> deleteBook(Book book) async {
    await ref.read(bookRepositoryProvider).deleteBook(book);
    state = AsyncData(
      (state.value ?? const <Book>[])
          .where((item) => item.id != book.id)
          .toList(),
    );
  }

  Future<void> saveReadingProgress(ReadingProgress progress) async {
    await ref.read(bookRepositoryProvider).saveProgress(progress);
    ref.invalidate(readingProgressProvider(progress.bookId));
    await _reloadBooks();
  }

  Future<void> refreshBooks() => _reloadBooks();

  Future<void> _reloadBooks() async {
    if (!ref.mounted) return;
    state = AsyncData(await ref.read(bookRepositoryProvider).loadBooks());
  }
}
