import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/pages/reader_page.dart';

void main() {
  test(
    'renders normal chapters eagerly and virtualizes oversized chapters',
    () {
      expect(shouldVirtualizeReaderChapter(0), isFalse);
      expect(
        shouldVirtualizeReaderChapter(eagerReaderChapterCharacterLimit),
        isFalse,
      );
      expect(
        shouldVirtualizeReaderChapter(eagerReaderChapterCharacterLimit + 1),
        isTrue,
      );
    },
  );
}
