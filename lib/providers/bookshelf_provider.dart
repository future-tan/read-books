import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/book.dart';
import '../services/book_storage_service.dart';
import '../services/file_import_service.dart';

final bookStorageServiceProvider = Provider((ref) => BookStorageService());
final fileImportServiceProvider = Provider((ref) => FileImportService());

final bookshelfControllerProvider =
    AsyncNotifierProvider<BookshelfController, List<Book>>(
      BookshelfController.new,
    );

class BookshelfController extends AsyncNotifier<List<Book>> {
  @override
  Future<List<Book>> build() {
    return ref.read(bookStorageServiceProvider).loadBooks();
  }

  Future<void> importBook() async {
    final books = state.value ?? const <Book>[];
    final imported = await ref
        .read(fileImportServiceProvider)
        .pickAndImport(books);
    final updated = [imported, ...books];
    await ref.read(bookStorageServiceProvider).saveBooks(updated);
    state = AsyncData(updated);
  }

  Future<void> deleteBook(Book book) async {
    final books = state.value ?? const <Book>[];
    await ref.read(bookStorageServiceProvider).deleteBookFile(book);
    final updated = books.where((item) => item.id != book.id).toList();
    await ref.read(bookStorageServiceProvider).saveBooks(updated);
    state = AsyncData(updated);
  }

  Future<void> updateReadingProgress({
    required String bookId,
    required double scrollOffset,
    required double progress,
  }) async {
    final books = state.value ?? const <Book>[];
    final updated = books.map((book) {
      if (book.id != bookId) return book;
      return book.copyWith(
        scrollOffset: scrollOffset,
        progress: progress.clamp(0, 1),
        lastReadAt: DateTime.now(),
      );
    }).toList();
    updated.sort(
      (a, b) =>
          (b.lastReadAt ?? b.createdAt).compareTo(a.lastReadAt ?? a.createdAt),
    );
    await ref.read(bookStorageServiceProvider).saveBooks(updated);
    state = AsyncData(updated);
  }
}
