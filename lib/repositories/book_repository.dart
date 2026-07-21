import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../models/book.dart';
import '../models/chapter.dart';
import '../models/epub_import.dart';
import '../models/reading_progress.dart';
import '../services/book_parsing_service.dart';

class BookRepository {
  BookRepository(this.database);

  static const legacyBooksKey = 'books_v1';
  final AppDatabase database;

  Future<void> migrateLegacyBooks() async {
    final preferences = await SharedPreferences.getInstance();
    final payload = preferences.getString(legacyBooksKey);
    if (payload == null || payload.isEmpty) return;
    late final List<Book> legacyBooks;
    try {
      legacyBooks = decodeLegacyBooks(payload);
    } on Object {
      return;
    }
    await database.transaction(() async {
      for (final book in legacyBooks) {
        await database
            .into(database.books)
            .insert(
              BooksCompanion.insert(
                id: book.id,
                name: book.name,
                filePath: book.filePath,
                fileSize: book.fileSize,
                encoding: const Value('unknown'),
                totalCharacters: const Value(0),
                totalChapters: const Value(0),
                createdAt: book.createdAt,
                lastReadAt: Value(book.lastReadAt),
                coverIndex: Value(book.coverIndex),
                parseStatus: const Value('pending'),
                fileType: const Value('txt'),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        await database
            .into(database.readingProgressEntries)
            .insert(
              ReadingProgressEntriesCompanion.insert(
                bookId: book.id,
                bookProgress: Value(book.progress),
                scrollOffset: Value(book.scrollOffset),
                updatedAt: book.lastReadAt ?? book.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });
    await preferences.remove(legacyBooksKey);
  }

  Future<List<Book>> loadBooks() async {
    final rows =
        await (database.select(database.books)..orderBy([
              (book) => OrderingTerm(
                expression: book.lastReadAt,
                mode: OrderingMode.desc,
                nulls: NullsOrder.last,
              ),
              (book) => OrderingTerm.desc(book.createdAt),
            ]))
            .get();
    final result = <Book>[];
    for (final row in rows) {
      final progress = await (database.select(
        database.readingProgressEntries,
      )..where((entry) => entry.bookId.equals(row.id))).getSingleOrNull();
      result.add(_toBook(row, progress));
    }
    return result;
  }

  Future<Book?> getBook(String id) async {
    final row = await (database.select(
      database.books,
    )..where((book) => book.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final progress = await (database.select(
      database.readingProgressEntries,
    )..where((entry) => entry.bookId.equals(id))).getSingleOrNull();
    return _toBook(row, progress);
  }

  Future<void> insertBook(Book book) async {
    await database.transaction(() async {
      await database
          .into(database.books)
          .insert(
            BooksCompanion.insert(
              id: book.id,
              name: book.name,
              filePath: book.filePath,
              fileSize: book.fileSize,
              encoding: Value(book.encoding),
              totalCharacters: Value(book.totalCharacters),
              totalChapters: Value(book.totalChapters),
              createdAt: book.createdAt,
              lastReadAt: Value(book.lastReadAt),
              coverIndex: Value(book.coverIndex),
              parseStatus: Value(book.parseStatus.name),
              parseError: Value(book.parseError),
              fileType: Value(book.fileType.name),
              author: Value(book.author),
              coverPath: Value(book.coverPath),
              description: Value(book.description),
              language: Value(book.language),
              fileHash: Value(book.fileHash),
            ),
          );
      await database
          .into(database.readingProgressEntries)
          .insert(
            ReadingProgressEntriesCompanion.insert(
              bookId: book.id,
              updatedAt: book.createdAt,
            ),
          );
    });
  }

  Future<void> insertEpubBook(Book book, List<EpubChapterData> chapters) async {
    await database.transaction(() async {
      await database
          .into(database.books)
          .insert(
            BooksCompanion.insert(
              id: book.id,
              name: book.name,
              filePath: book.filePath,
              fileSize: book.fileSize,
              encoding: Value(book.encoding),
              totalCharacters: Value(book.totalCharacters),
              totalChapters: Value(chapters.length),
              createdAt: book.createdAt,
              lastReadAt: Value(book.lastReadAt),
              coverIndex: Value(book.coverIndex),
              parseStatus: const Value('ready'),
              parseError: const Value(null),
              fileType: const Value('epub'),
              author: Value(book.author),
              coverPath: Value(book.coverPath),
              description: Value(book.description),
              language: Value(book.language),
              fileHash: Value(book.fileHash),
            ),
          );
      await database
          .into(database.readingProgressEntries)
          .insert(
            ReadingProgressEntriesCompanion.insert(
              bookId: book.id,
              updatedAt: book.createdAt,
            ),
          );
      await database.batch((batch) {
        batch.insertAll(database.chapters, [
          for (final chapter in chapters)
            ChaptersCompanion.insert(
              bookId: book.id,
              chapterIndex: chapter.chapterIndex,
              title: chapter.title,
              startOffset: 0,
              endOffset: 0,
              sourceHref: Value(chapter.sourceHref),
              epubCfi: Value(chapter.epubCfi),
            ),
        ]);
      });
    });
  }

  Future<void> markParsing(String bookId) {
    return (database.update(
      database.books,
    )..where((book) => book.id.equals(bookId))).write(
      const BooksCompanion(
        parseStatus: Value('parsing'),
        parseError: Value(null),
      ),
    );
  }

  Future<void> markParseFailed(String bookId, Object error) {
    return (database.update(
      database.books,
    )..where((book) => book.id.equals(bookId))).write(
      BooksCompanion(
        parseStatus: const Value('failed'),
        parseError: Value(error.toString()),
      ),
    );
  }

  Future<void> saveParseResult(String bookId, BookParseResult result) async {
    await database.transaction(() async {
      await (database.delete(
        database.chapters,
      )..where((chapter) => chapter.bookId.equals(bookId))).go();
      await database.batch((batch) {
        batch.insertAll(database.chapters, [
          for (final chapter in result.chapters)
            ChaptersCompanion.insert(
              bookId: bookId,
              chapterIndex: chapter.chapterIndex,
              title: chapter.title,
              startOffset: chapter.startOffset,
              endOffset: chapter.endOffset,
            ),
        ]);
      });
      await (database.update(
        database.books,
      )..where((book) => book.id.equals(bookId))).write(
        BooksCompanion(
          encoding: Value(result.encoding.id),
          totalCharacters: Value(result.totalCharacters),
          totalChapters: Value(result.chapters.length),
          parseStatus: const Value('ready'),
          parseError: const Value(null),
        ),
      );
    });
  }

  Future<List<BookChapter>> loadChapters(String bookId) async {
    final rows =
        await (database.select(database.chapters)
              ..where((chapter) => chapter.bookId.equals(bookId))
              ..orderBy([(chapter) => OrderingTerm.asc(chapter.chapterIndex)]))
            .get();
    return [
      for (final row in rows)
        BookChapter(
          id: row.id,
          bookId: row.bookId,
          chapterIndex: row.chapterIndex,
          title: row.title,
          startOffset: row.startOffset,
          endOffset: row.endOffset,
          sourceHref: row.sourceHref,
          epubCfi: row.epubCfi,
        ),
    ];
  }

  Future<ReadingProgress> loadProgress(String bookId) async {
    final row = await (database.select(
      database.readingProgressEntries,
    )..where((entry) => entry.bookId.equals(bookId))).getSingleOrNull();
    return row == null
        ? ReadingProgress(bookId: bookId, updatedAt: DateTime.now())
        : _toProgress(row);
  }

  Future<void> saveProgress(ReadingProgress progress) async {
    await database
        .into(database.readingProgressEntries)
        .insertOnConflictUpdate(
          ReadingProgressEntriesCompanion.insert(
            bookId: progress.bookId,
            chapterId: Value(progress.chapterId),
            chapterIndex: Value(progress.chapterIndex),
            characterOffset: Value(progress.characterOffset),
            chapterProgress: Value(progress.chapterProgress.clamp(0, 1)),
            bookProgress: Value(progress.bookProgress.clamp(0, 1)),
            scrollOffset: Value(progress.scrollOffset),
            chapterHref: Value(progress.chapterHref),
            epubCfi: Value(progress.epubCfi),
            updatedAt: progress.updatedAt,
          ),
        );
    await (database.update(database.books)
          ..where((book) => book.id.equals(progress.bookId)))
        .write(BooksCompanion(lastReadAt: Value(progress.updatedAt)));
  }

  Future<void> deleteBook(Book book) async {
    await (database.delete(
      database.books,
    )..where((row) => row.id.equals(book.id))).go();
    final file = File(book.filePath);
    if (await file.exists()) await file.delete();
    final cache = File('${book.filePath}.utf16cache');
    if (await cache.exists()) await cache.delete();
    final coverPath = book.coverPath;
    if (coverPath != null) {
      final cover = File(coverPath);
      if (await cover.exists()) await cover.delete();
    }
    if (book.fileType == BookFileType.epub) {
      final directory = File(book.filePath).parent;
      if (await directory.exists() && (await directory.list().isEmpty)) {
        await directory.delete();
      }
    }
  }

  Book _toBook(BookRecord row, ReadingProgressRecord? progress) {
    return Book(
      id: row.id,
      name: row.name,
      filePath: row.filePath,
      fileSize: row.fileSize,
      progress: progress?.bookProgress ?? 0,
      scrollOffset: progress?.scrollOffset ?? 0,
      createdAt: row.createdAt,
      lastReadAt: row.lastReadAt,
      coverIndex: row.coverIndex,
      encoding: row.encoding,
      totalCharacters: row.totalCharacters,
      totalChapters: row.totalChapters,
      parseStatus: BookParseStatus.values.firstWhere(
        (status) => status.name == row.parseStatus,
        orElse: () => BookParseStatus.pending,
      ),
      parseError: row.parseError,
      fileType: BookFileType.fromId(row.fileType),
      author: row.author,
      coverPath: row.coverPath,
      description: row.description,
      language: row.language,
      fileHash: row.fileHash,
    );
  }

  ReadingProgress _toProgress(ReadingProgressRecord row) => ReadingProgress(
    bookId: row.bookId,
    chapterId: row.chapterId,
    chapterIndex: row.chapterIndex,
    characterOffset: row.characterOffset,
    chapterProgress: row.chapterProgress,
    bookProgress: row.bookProgress,
    scrollOffset: row.scrollOffset,
    chapterHref: row.chapterHref,
    epubCfi: row.epubCfi,
    updatedAt: row.updatedAt,
  );
}

List<Book> decodeLegacyBooks(String payload) {
  final decoded = jsonDecode(payload) as List<dynamic>;
  return decoded
      .map((item) => Book.fromJson(Map<String, Object?>.from(item as Map)))
      .toList();
}
