class ReaderLocation {
  const ReaderLocation({
    required this.bookId,
    this.chapterId,
    this.chapterIndex = 0,
    this.characterOffset,
    this.chapterHref,
    this.epubCfi,
    this.chapterProgress = 0,
    this.bookProgress = 0,
    this.scrollOffset = 0,
  });

  final String bookId;
  final String? chapterId;
  final int chapterIndex;
  final int? characterOffset;
  final String? chapterHref;
  final String? epubCfi;
  final double chapterProgress;
  final double bookProgress;
  final double scrollOffset;

  ReaderLocation copyWith({
    String? chapterId,
    int? chapterIndex,
    int? characterOffset,
    String? chapterHref,
    String? epubCfi,
    double? chapterProgress,
    double? bookProgress,
    double? scrollOffset,
    bool clearChapterId = false,
    bool clearCharacterOffset = false,
    bool clearChapterHref = false,
    bool clearEpubCfi = false,
  }) {
    return ReaderLocation(
      bookId: bookId,
      chapterId: clearChapterId ? null : chapterId ?? this.chapterId,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      characterOffset: clearCharacterOffset
          ? null
          : characterOffset ?? this.characterOffset,
      chapterHref: clearChapterHref ? null : chapterHref ?? this.chapterHref,
      epubCfi: clearEpubCfi ? null : epubCfi ?? this.epubCfi,
      chapterProgress: chapterProgress ?? this.chapterProgress,
      bookProgress: bookProgress ?? this.bookProgress,
      scrollOffset: scrollOffset ?? this.scrollOffset,
    );
  }
}
