import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/models/book.dart';

void main() {
  test('book JSON round-trip keeps reading progress', () {
    final book = Book(
      id: 'book-1',
      name: '测试小说',
      filePath: '/books/book-1.txt',
      fileSize: 4096,
      progress: 0.42,
      scrollOffset: 812,
      createdAt: DateTime(2026, 7, 17),
      lastReadAt: DateTime(2026, 7, 17, 14, 30),
      coverIndex: 3,
      fileHash: 'abc123',
    );

    final restored = Book.fromJson(book.toJson());
    expect(restored.id, book.id);
    expect(restored.progress, 0.42);
    expect(restored.scrollOffset, 812);
    expect(restored.coverIndex, 3);
    expect(restored.fileHash, 'abc123');
  });
}
