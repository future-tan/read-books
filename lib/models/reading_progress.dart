class ReadingProgress {
  const ReadingProgress({
    required this.bookId,
    this.chapterId,
    this.chapterIndex = 0,
    this.characterOffset = 0,
    this.chapterProgress = 0,
    this.bookProgress = 0,
    this.scrollOffset = 0,
    this.chapterHref,
    this.epubCfi,
    required this.updatedAt,
  });

  final String bookId;
  final int? chapterId;
  final int chapterIndex;
  final int characterOffset;
  final double chapterProgress;
  final double bookProgress;
  final double scrollOffset;
  final String? chapterHref;
  final String? epubCfi;
  final DateTime updatedAt;

  ReadingProgress copyWith({
    int? chapterId,
    int? chapterIndex,
    int? characterOffset,
    double? chapterProgress,
    double? bookProgress,
    double? scrollOffset,
    String? chapterHref,
    String? epubCfi,
    bool clearChapterHref = false,
    bool clearEpubCfi = false,
    DateTime? updatedAt,
  }) {
    return ReadingProgress(
      bookId: bookId,
      chapterId: chapterId ?? this.chapterId,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      characterOffset: characterOffset ?? this.characterOffset,
      chapterProgress: chapterProgress ?? this.chapterProgress,
      bookProgress: bookProgress ?? this.bookProgress,
      scrollOffset: scrollOffset ?? this.scrollOffset,
      chapterHref: clearChapterHref ? null : chapterHref ?? this.chapterHref,
      epubCfi: clearEpubCfi ? null : epubCfi ?? this.epubCfi,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
