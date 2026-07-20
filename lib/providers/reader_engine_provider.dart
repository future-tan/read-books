import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/book.dart';
import '../reader/reader_engine.dart';
import '../reader/reader_engine_factory.dart';
import 'bookshelf_provider.dart';
import 'reader_settings_provider.dart';

final readerEngineFactoryProvider = Provider(
  (ref) => ReaderEngineFactory(
    bookRepository: ref.watch(bookRepositoryProvider),
    parsingService: ref.watch(bookParsingServiceProvider),
    settingsService: ref.watch(readerSettingsServiceProvider),
  ),
);

final readerEngineProvider = Provider.autoDispose.family<ReaderEngine, Book>(
  (ref, book) => ref.watch(readerEngineFactoryProvider).create(book),
);
