class BookChapter {
  const BookChapter({
    required this.id,
    required this.bookId,
    required this.chapterIndex,
    required this.title,
    required this.startOffset,
    required this.endOffset,
    this.sourceHref,
    this.epubCfi,
  });

  final int id;
  final String bookId;
  final int chapterIndex;
  final String title;
  final int startOffset;
  final int endOffset;
  final String? sourceHref;
  final String? epubCfi;

  int get length => endOffset - startOffset;
}

class ParsedChapter {
  const ParsedChapter({
    required this.chapterIndex,
    required this.title,
    required this.startOffset,
    required this.endOffset,
  });

  final int chapterIndex;
  final String title;
  final int startOffset;
  final int endOffset;
}
