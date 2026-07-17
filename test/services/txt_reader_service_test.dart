import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/services/txt_reader_service.dart';

void main() {
  test(
    'large TXT content is split into lazy render chunks without data loss',
    () {
      final paragraph = '雨落在长安城的青石板上，故事沿着长街缓缓展开。\n\n';
      final content = List.filled(3000, paragraph).join();

      final chunks = splitTextIntoChunks(content);

      expect(chunks.length, greaterThan(10));
      expect(chunks.every((chunk) => chunk.length <= 6400), isTrue);
      expect(chunks.join(), content);
    },
  );

  test('chunking never separates a UTF-16 surrogate pair', () {
    const emoji = '📖';
    final content = '${List.filled(4799, '字').join()}$emoji结尾';

    final chunks = splitTextIntoChunks(content);

    expect(chunks.join(), content);
    expect(chunks.any((chunk) => chunk.contains(emoji)), isTrue);
  });
}
