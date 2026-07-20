import '../models/book.dart';
import '../models/book_search_result.dart';
import '../models/reader_chapter.dart';
import '../models/reader_location.dart';
import '../models/reader_settings.dart';

abstract interface class ReaderEngine {
  Future<void> open(Book book);

  Future<void> close();

  Future<List<ReaderChapter>> getChapters();

  Future<void> goToChapter(String chapterId);

  Future<void> restoreLocation(ReaderLocation location);

  Future<ReaderLocation> getCurrentLocation();

  Future<void> updateSettings(ReaderSettings settings);

  Future<List<BookSearchResult>> search(String keyword);

  Future<List<String>> loadCurrentChapterContent();

  Future<void> saveLocation(ReaderLocation location);
}
