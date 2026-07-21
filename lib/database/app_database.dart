import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@DataClassName('BookRecord')
class Books extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get filePath => text()();
  IntColumn get fileSize => integer()();
  TextColumn get encoding => text().withDefault(const Constant('unknown'))();
  IntColumn get totalCharacters => integer().withDefault(const Constant(0))();
  IntColumn get totalChapters => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastReadAt => dateTime().nullable()();
  IntColumn get coverIndex => integer().withDefault(const Constant(1))();
  TextColumn get parseStatus => text().withDefault(const Constant('pending'))();
  TextColumn get parseError => text().nullable()();
  TextColumn get fileType => text().withDefault(const Constant('txt'))();
  TextColumn get author => text().nullable()();
  TextColumn get coverPath => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get language => text().nullable()();
  TextColumn get fileHash => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ChapterRecord')
class Chapters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get chapterIndex => integer()();
  TextColumn get title => text()();
  IntColumn get startOffset => integer()();
  IntColumn get endOffset => integer()();
  TextColumn get sourceHref => text().nullable()();
  TextColumn get epubCfi => text().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {bookId, chapterIndex},
  ];
}

@DataClassName('ReadingProgressRecord')
class ReadingProgressEntries extends Table {
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get chapterId => integer().nullable().references(
    Chapters,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get chapterIndex => integer().withDefault(const Constant(0))();
  IntColumn get characterOffset => integer().withDefault(const Constant(0))();
  RealColumn get chapterProgress => real().withDefault(const Constant(0))();
  RealColumn get bookProgress => real().withDefault(const Constant(0))();
  RealColumn get scrollOffset => real().withDefault(const Constant(0))();
  TextColumn get chapterHref => text().nullable()();
  TextColumn get epubCfi => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {bookId};

  @override
  String get tableName => 'reading_progress';
}

@DriftDatabase(tables: [Books, Chapters, ReadingProgressEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.defaults() : super(driftDatabase(name: 'novel_reader'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(books, books.fileType);
        await migrator.addColumn(books, books.author);
        await migrator.addColumn(books, books.coverPath);
        await migrator.addColumn(books, books.description);
        await migrator.addColumn(books, books.language);
        await migrator.addColumn(chapters, chapters.sourceHref);
        await migrator.addColumn(chapters, chapters.epubCfi);
        await migrator.addColumn(
          readingProgressEntries,
          readingProgressEntries.chapterHref,
        );
        await migrator.addColumn(
          readingProgressEntries,
          readingProgressEntries.epubCfi,
        );
      }
      if (from < 3) {
        await migrator.addColumn(books, books.fileHash);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
