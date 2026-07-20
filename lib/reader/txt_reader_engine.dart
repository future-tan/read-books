import '../models/book.dart';
import '../models/book_search_result.dart';
import '../models/chapter.dart';
import '../models/reader_chapter.dart';
import '../models/reader_location.dart';
import '../models/reader_settings.dart';
import '../models/reading_progress.dart';
import '../repositories/book_repository.dart';
import '../services/book_parsing_service.dart';
import '../services/reader_settings_service.dart';
import '../services/text_encoding_service.dart';
import 'reader_engine.dart';

class TxtReaderEngine implements ReaderEngine {
  TxtReaderEngine({
    required BookRepository bookRepository,
    required BookParsingService parsingService,
    required ReaderSettingsService settingsService,
  }) : _bookRepository = bookRepository,
       _parsingService = parsingService,
       _settingsService = settingsService;

  final BookRepository _bookRepository;
  final BookParsingService _parsingService;
  final ReaderSettingsService _settingsService;

  Book? _book;
  List<BookChapter> _txtChapters = const [];
  List<ReaderChapter> _chapters = const [];
  ReaderLocation? _location;

  @override
  Future<void> open(Book book) async {
    if (book.fileType != BookFileType.txt) {
      throw UnsupportedError('TxtReaderEngine can only open TXT books');
    }
    _book = book;
    _txtChapters = await _bookRepository.loadChapters(book.id);
    _chapters = [
      for (final chapter in _txtChapters)
        ReaderChapter(
          id: chapter.id.toString(),
          bookId: chapter.bookId,
          index: chapter.chapterIndex,
          title: chapter.title,
          startOffset: chapter.startOffset,
          endOffset: chapter.endOffset,
        ),
    ];
    final saved = await _bookRepository.loadProgress(book.id);
    await restoreLocation(_fromProgress(saved));
  }

  @override
  Future<void> close() async {
    _book = null;
    _txtChapters = const [];
    _chapters = const [];
    _location = null;
  }

  @override
  Future<List<ReaderChapter>> getChapters() async =>
      List.unmodifiable(_chapters);

  @override
  Future<void> goToChapter(String chapterId) async {
    final chapter = _chapterById(chapterId);
    final location = ReaderLocation(
      bookId: _requireBook().id,
      chapterId: chapter.id,
      chapterIndex: chapter.index,
      characterOffset: chapter.startOffset,
      chapterProgress: 0,
      bookProgress: _bookProgress(chapter.startOffset ?? 0),
    );
    await saveLocation(location);
  }

  @override
  Future<void> restoreLocation(ReaderLocation location) async {
    final book = _requireBook();
    if (location.bookId != book.id) {
      throw ArgumentError.value(location.bookId, 'location.bookId');
    }
    if (_chapters.isEmpty) {
      _location = location;
      return;
    }
    final chapter = _resolveChapter(location);
    final start = chapter.startOffset ?? 0;
    final end = chapter.endOffset ?? start;
    var characterOffset = location.characterOffset;
    if (characterOffset == null ||
        characterOffset < start ||
        characterOffset > end) {
      characterOffset =
          start +
          ((end - start) * location.chapterProgress.clamp(0, 1)).round();
    }
    final chapterLength = end - start;
    final chapterProgress = chapterLength == 0
        ? 0.0
        : ((characterOffset - start) / chapterLength).clamp(0, 1).toDouble();
    _location = ReaderLocation(
      bookId: book.id,
      chapterId: chapter.id,
      chapterIndex: chapter.index,
      characterOffset: characterOffset,
      chapterProgress: chapterProgress,
      bookProgress: location.bookProgress > 0
          ? location.bookProgress.clamp(0, 1).toDouble()
          : _bookProgress(characterOffset),
      scrollOffset: location.scrollOffset,
    );
  }

  @override
  Future<ReaderLocation> getCurrentLocation() async {
    final location = _location;
    if (location == null) throw StateError('TXT reader is not open');
    return location;
  }

  @override
  Future<void> updateSettings(ReaderSettings settings) =>
      _settingsService.save(settings);

  @override
  Future<List<BookSearchResult>> search(String keyword) {
    throw UnsupportedError('TXT search has not been implemented yet');
  }

  @override
  Future<List<String>> loadCurrentChapterContent() {
    final book = _requireBook();
    final location = _location;
    if (location == null) throw StateError('TXT reader is not open');
    final chapter = _chapterById(location.chapterId);
    return _parsingService.loadChapter(
      filePath: book.filePath,
      encoding: TextEncoding.fromId(book.encoding),
      startOffset: chapter.startOffset!,
      endOffset: chapter.endOffset!,
    );
  }

  @override
  Future<void> saveLocation(ReaderLocation location) async {
    await restoreLocation(location);
    final current = await getCurrentLocation();
    await _bookRepository.saveProgress(
      ReadingProgress(
        bookId: current.bookId,
        chapterId: int.tryParse(current.chapterId ?? ''),
        chapterIndex: current.chapterIndex,
        characterOffset: current.characterOffset ?? 0,
        chapterProgress: current.chapterProgress,
        bookProgress: current.bookProgress,
        scrollOffset: current.scrollOffset,
        chapterHref: current.chapterHref,
        epubCfi: current.epubCfi,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Book _requireBook() {
    final book = _book;
    if (book == null) throw StateError('TXT reader is not open');
    return book;
  }

  ReaderChapter _chapterById(String? id) {
    if (id == null) throw StateError('No chapter is selected');
    return _chapters.firstWhere(
      (chapter) => chapter.id == id,
      orElse: () => throw StateError('Unknown chapter: $id'),
    );
  }

  ReaderChapter _resolveChapter(ReaderLocation location) {
    if (location.chapterId != null) {
      final match = _chapters.where(
        (chapter) => chapter.id == location.chapterId,
      );
      if (match.isNotEmpty) return match.first;
    }
    final characterOffset = location.characterOffset;
    if (characterOffset != null) {
      final match = _chapters.where((chapter) {
        final start = chapter.startOffset;
        final end = chapter.endOffset;
        return start != null &&
            end != null &&
            characterOffset >= start &&
            characterOffset < end;
      });
      if (match.isNotEmpty) return match.first;
    }
    if (location.chapterIndex >= 0 &&
        location.chapterIndex < _chapters.length) {
      return _chapters[location.chapterIndex];
    }
    final book = _requireBook();
    if (location.bookProgress > 0 && book.totalCharacters > 0) {
      final target = (book.totalCharacters * location.bookProgress).round();
      final match = _chapters.where((chapter) {
        final start = chapter.startOffset;
        final end = chapter.endOffset;
        return start != null && end != null && target >= start && target < end;
      });
      if (match.isNotEmpty) return match.first;
    }
    return _chapters.first;
  }

  double _bookProgress(int characterOffset) {
    final total = _requireBook().totalCharacters;
    return total == 0 ? 0 : (characterOffset / total).clamp(0, 1).toDouble();
  }

  ReaderLocation _fromProgress(ReadingProgress progress) => ReaderLocation(
    bookId: progress.bookId,
    chapterId: progress.chapterId?.toString(),
    chapterIndex: progress.chapterIndex,
    characterOffset: progress.characterOffset,
    chapterHref: progress.chapterHref,
    epubCfi: progress.epubCfi,
    chapterProgress: progress.chapterProgress,
    bookProgress: progress.bookProgress,
    scrollOffset: progress.scrollOffset,
  );
}
