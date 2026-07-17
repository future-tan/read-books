import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';

class BookStorageService {
  static const _booksKey = 'books_v1';

  Future<List<Book>> loadBooks() async {
    final preferences = await SharedPreferences.getInstance();
    final payload = preferences.getString(_booksKey);
    if (payload == null || payload.isEmpty) return const [];

    try {
      final decoded = jsonDecode(payload) as List<dynamic>;
      return decoded
          .map((item) => Book.fromJson(Map<String, Object?>.from(item as Map)))
          .toList()
        ..sort(_sortByLastRead);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<void> saveBooks(List<Book> books) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _booksKey,
      jsonEncode(books.map((book) => book.toJson()).toList()),
    );
  }

  Future<void> deleteBookFile(Book book) async {
    final file = File(book.filePath);
    if (await file.exists()) await file.delete();
  }

  static int _sortByLastRead(Book a, Book b) {
    final aDate = a.lastReadAt ?? a.createdAt;
    final bDate = b.lastReadAt ?? b.createdAt;
    return bDate.compareTo(aDate);
  }
}
