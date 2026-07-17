import '../models/chapter.dart';

final List<RegExp> _chapterPatterns = [
  RegExp(r'^第[零一二三四五六七八九十百千万\d]+[章回卷节].*$'),
  RegExp(r'^卷[零一二三四五六七八九十百千万\d]+.*$'),
  RegExp(r'^Chapter\s+\d+.*$', caseSensitive: false),
  RegExp(r'^\d+[、.]\s*.+$'),
];

List<ParsedChapter> parseChapters(String content) {
  if (content.isEmpty) {
    return const [
      ParsedChapter(chapterIndex: 0, title: '正文', startOffset: 0, endOffset: 0),
    ];
  }

  final headings = <({int offset, String title})>[];
  var offset = 0;
  for (final match in RegExp(r'.*(?:\r\n|\n|\r|$)').allMatches(content)) {
    final raw = match.group(0)!;
    final line = raw.replaceFirst(RegExp(r'[\r\n]+$'), '').trim();
    if (line.isNotEmpty &&
        line.length <= 60 &&
        _chapterPatterns.any((pattern) => pattern.hasMatch(line))) {
      final leading = raw.indexOf(line);
      headings.add((offset: offset + (leading < 0 ? 0 : leading), title: line));
    }
    offset = match.end;
    if (match.start == match.end) break;
  }

  if (headings.isEmpty) {
    return [
      ParsedChapter(
        chapterIndex: 0,
        title: '正文',
        startOffset: 0,
        endOffset: content.length,
      ),
    ];
  }

  final ranges = <({String title, int start, int end})>[];
  if (content.substring(0, headings.first.offset).trim().isNotEmpty) {
    ranges.add((title: '正文', start: 0, end: headings.first.offset));
  }
  for (var index = 0; index < headings.length; index++) {
    final start = headings[index].offset;
    final end = index + 1 < headings.length
        ? headings[index + 1].offset
        : content.length;
    if (end > start && content.substring(start, end).trim().isNotEmpty) {
      ranges.add((title: headings[index].title, start: start, end: end));
    }
  }

  return [
    for (var index = 0; index < ranges.length; index++)
      ParsedChapter(
        chapterIndex: index,
        title: ranges[index].title,
        startOffset: ranges[index].start,
        endOffset: ranges[index].end,
      ),
  ];
}
