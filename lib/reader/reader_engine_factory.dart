import '../models/book.dart';
import '../repositories/book_repository.dart';
import '../services/book_parsing_service.dart';
import '../services/reader_settings_service.dart';
import 'reader_engine.dart';
import 'txt_reader_engine.dart';

class ReaderEngineFactory {
  const ReaderEngineFactory({
    required this.bookRepository,
    required this.parsingService,
    required this.settingsService,
  });

  final BookRepository bookRepository;
  final BookParsingService parsingService;
  final ReaderSettingsService settingsService;

  ReaderEngine create(Book book) {
    switch (book.fileType) {
      case BookFileType.txt:
        return TxtReaderEngine(
          bookRepository: bookRepository,
          parsingService: parsingService,
          settingsService: settingsService,
        );
      case BookFileType.epub:
        throw UnsupportedError('EPUB reader has not been implemented yet');
    }
  }
}
