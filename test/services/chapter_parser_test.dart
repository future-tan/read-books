import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/services/chapter_parser.dart';

void main() {
  test('recognizes all required chapter title formats in source order', () {
    const text =
        '简介内容\n'
        '第一章 入城\n正文一\n'
        '卷二 风起\n正文二\n'
        'Chapter 3 Night\n正文三\n'
        '4、归途\n正文四';

    final chapters = parseChapters(text);

    expect(chapters.map((item) => item.title), [
      '正文',
      '第一章 入城',
      '卷二 风起',
      'Chapter 3 Night',
      '4、归途',
    ]);
    expect(chapters.map((item) => item.chapterIndex), [0, 1, 2, 3, 4]);
    expect(chapters.every((item) => item.endOffset > item.startOffset), isTrue);
    for (var index = 1; index < chapters.length; index++) {
      expect(chapters[index].startOffset, chapters[index - 1].endOffset);
    }
  });

  test('uses one 正文章 when no heading is found', () {
    const text = '这是没有章节标题的短篇小说。\n第二段。';
    final chapters = parseChapters(text);

    expect(chapters, hasLength(1));
    expect(chapters.single.title, '正文');
    expect(chapters.single.startOffset, 0);
    expect(chapters.single.endOffset, text.length);
  });

  test('ignores overlong and inline heading-like text', () {
    final longTitle = '第一章 ${List.filled(70, '长').join()}';
    final text = '他说第一章 并不是标题\n$longTitle\n普通正文';

    final chapters = parseChapters(text);

    expect(chapters, hasLength(1));
    expect(chapters.single.title, '正文');
  });
}
