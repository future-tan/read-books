import 'reader_location.dart';

class BookSearchResult {
  const BookSearchResult({
    required this.chapterTitle,
    required this.excerpt,
    required this.location,
  });

  final String chapterTitle;
  final String excerpt;
  final ReaderLocation location;
}
