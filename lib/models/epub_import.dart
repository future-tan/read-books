import 'dart:typed_data';

class EpubChapterData {
  const EpubChapterData({
    required this.chapterIndex,
    required this.title,
    required this.sourceHref,
    this.epubCfi,
  });

  final int chapterIndex;
  final String title;
  final String sourceHref;
  final String? epubCfi;
}

class EpubParseResult {
  const EpubParseResult({
    required this.title,
    required this.author,
    required this.description,
    required this.language,
    required this.chapters,
    required this.coverJpeg,
  });

  final String title;
  final String author;
  final String? description;
  final String? language;
  final List<EpubChapterData> chapters;
  final Uint8List? coverJpeg;
}
