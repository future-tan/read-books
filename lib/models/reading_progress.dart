class ReadingProgress {
  const ReadingProgress({
    required this.bookId,
    this.chapterId,
    this.chapterIndex = 0,
    this.characterOffset = 0,
    this.chapterProgress = 0,
    this.bookProgress = 0,
    this.scrollOffset = 0,
    required this.updatedAt,
  });

  final String bookId;
  final int? chapterId;
  final int chapterIndex;
  final int characterOffset;
  final double chapterProgress;
  final double bookProgress;
  final double scrollOffset;
  final DateTime updatedAt;

  ReadingProgress copyWith({
    int? chapterId,
    int? chapterIndex,
    int? characterOffset,
    double? chapterProgress,
    double? bookProgress,
    double? scrollOffset,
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
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
