class ReaderChapter {
  const ReaderChapter({
    required this.id,
    required this.bookId,
    required this.index,
    required this.title,
    this.startOffset,
    this.endOffset,
    this.sourceHref,
    this.epubCfi,
  });

  final String id;
  final String bookId;
  final int index;
  final String title;
  final int? startOffset;
  final int? endOffset;
  final String? sourceHref;
  final String? epubCfi;

  int? get length {
    final start = startOffset;
    final end = endOffset;
    return start == null || end == null ? null : end - start;
  }
}
