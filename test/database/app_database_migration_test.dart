import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('migrates schema v1 to v3 without losing TXT data', () async {
    final sqlite = sqlite3.openInMemory();
    sqlite.execute('''
      PRAGMA foreign_keys = ON;
      CREATE TABLE books (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_size INTEGER NOT NULL,
        encoding TEXT NOT NULL DEFAULT 'unknown',
        total_characters INTEGER NOT NULL DEFAULT 0,
        total_chapters INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        last_read_at INTEGER NULL,
        cover_index INTEGER NOT NULL DEFAULT 1,
        parse_status TEXT NOT NULL DEFAULT 'pending',
        parse_error TEXT NULL
      );
      CREATE TABLE chapters (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL REFERENCES books(id) ON DELETE CASCADE,
        chapter_index INTEGER NOT NULL,
        title TEXT NOT NULL,
        start_offset INTEGER NOT NULL,
        end_offset INTEGER NOT NULL,
        UNIQUE(book_id, chapter_index)
      );
      CREATE TABLE reading_progress (
        book_id TEXT NOT NULL PRIMARY KEY REFERENCES books(id) ON DELETE CASCADE,
        chapter_id INTEGER NULL REFERENCES chapters(id) ON DELETE SET NULL,
        chapter_index INTEGER NOT NULL DEFAULT 0,
        character_offset INTEGER NOT NULL DEFAULT 0,
        chapter_progress REAL NOT NULL DEFAULT 0,
        book_progress REAL NOT NULL DEFAULT 0,
        scroll_offset REAL NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL
      );
      INSERT INTO books (
        id, name, file_path, file_size, encoding, total_characters,
        total_chapters, created_at, cover_index, parse_status
      ) VALUES (
        'legacy-txt', 'Legacy TXT', '/books/legacy.txt', 2048, 'utf-8',
        1200, 1, 1784505600, 2, 'ready'
      );
      INSERT INTO chapters (
        id, book_id, chapter_index, title, start_offset, end_offset
      ) VALUES (7, 'legacy-txt', 0, 'Chapter 1', 0, 1200);
      INSERT INTO reading_progress (
        book_id, chapter_id, chapter_index, character_offset,
        chapter_progress, book_progress, scroll_offset, updated_at
      ) VALUES ('legacy-txt', 7, 0, 360, 0.3, 0.3, 88, 1784505600);
      PRAGMA user_version = 1;
    ''');

    final database = AppDatabase(NativeDatabase.opened(sqlite));
    addTearDown(database.close);

    final book = await database.select(database.books).getSingle();
    final chapter = await database.select(database.chapters).getSingle();
    final progress = await database
        .select(database.readingProgressEntries)
        .getSingle();

    expect(database.schemaVersion, 3);
    expect(book.id, 'legacy-txt');
    expect(book.fileType, 'txt');
    expect(book.author, isNull);
    expect(book.coverPath, isNull);
    expect(book.description, isNull);
    expect(book.language, isNull);
    expect(book.fileHash, isNull);
    expect(chapter.id, 7);
    expect(chapter.startOffset, 0);
    expect(chapter.endOffset, 1200);
    expect(chapter.sourceHref, isNull);
    expect(chapter.epubCfi, isNull);
    expect(progress.chapterId, 7);
    expect(progress.characterOffset, 360);
    expect(progress.chapterHref, isNull);
    expect(progress.epubCfi, isNull);
  });
}
