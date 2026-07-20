import 'dart:convert';
import 'dart:typed_data';

import 'package:dart3_big5/big5.dart';
import 'package:fast_gbk/fast_gbk.dart' as fast_gbk;

enum TextEncoding {
  unknown('unknown', '自动检测'),
  utf8('utf-8', 'UTF-8'),
  utf8Bom('utf-8-bom', 'UTF-8 BOM'),
  utf16Le('utf-16le', 'UTF-16 LE'),
  utf16Be('utf-16be', 'UTF-16 BE'),
  gbk('gbk', 'GBK'),
  gb2312('gb2312', 'GB2312'),
  big5('big5', 'Big5');

  const TextEncoding(this.id, this.label);
  final String id;
  final String label;

  static TextEncoding fromId(String? value) => values.firstWhere(
    (encoding) => encoding.id == value,
    orElse: () => unknown,
  );
}

class DecodedText {
  const DecodedText({required this.text, required this.encoding});
  final String text;
  final TextEncoding encoding;
}

DecodedText decodeTextBytes(
  Uint8List bytes, {
  TextEncoding forcedEncoding = TextEncoding.unknown,
}) {
  if (forcedEncoding != TextEncoding.unknown) {
    return DecodedText(
      text: _stripBom(_decode(bytes, forcedEncoding)),
      encoding: forcedEncoding,
    );
  }

  if (_startsWith(bytes, const [0xEF, 0xBB, 0xBF])) {
    return DecodedText(
      text: utf8.decode(bytes.sublist(3), allowMalformed: false),
      encoding: TextEncoding.utf8Bom,
    );
  }
  if (_startsWith(bytes, const [0xFF, 0xFE])) {
    return DecodedText(
      text: _decodeUtf16(bytes.sublist(2), littleEndian: true),
      encoding: TextEncoding.utf16Le,
    );
  }
  if (_startsWith(bytes, const [0xFE, 0xFF])) {
    return DecodedText(
      text: _decodeUtf16(bytes.sublist(2), littleEndian: false),
      encoding: TextEncoding.utf16Be,
    );
  }

  try {
    return DecodedText(
      text: utf8.decode(bytes, allowMalformed: false),
      encoding: TextEncoding.utf8,
    );
  } on FormatException {
    // UTF-8 严格解码失败后，再根据文本可信度判断传统中文编码。
  }

  final candidates = <DecodedText>[
    DecodedText(
      text: fast_gbk.GbkCodec(allowMalformed: true).decode(bytes),
      encoding: TextEncoding.gbk,
    ),
  ];
  if (_isStructurallyValidBig5(bytes)) {
    try {
      candidates.add(
        DecodedText(text: Big5.decode(bytes), encoding: TextEncoding.big5),
      );
    } on Object {
      // 无效的 Big5 字节序列不参与候选编码排序。
    }
  }
  if (candidates.isEmpty) {
    throw const FormatException('无法识别文本编码');
  }
  final ranked = [
    for (final candidate in candidates)
      (candidate: candidate, score: _textScore(candidate.text)),
  ]..sort((a, b) => b.score.compareTo(a.score));
  if (ranked.first.score < 0) {
    throw const FormatException('无法识别文本编码');
  }
  return ranked.first.candidate;
}

String _decode(Uint8List bytes, TextEncoding encoding) {
  switch (encoding) {
    case TextEncoding.utf8:
    case TextEncoding.utf8Bom:
      return utf8.decode(bytes, allowMalformed: false);
    case TextEncoding.utf16Le:
      return _decodeUtf16(
        _withoutPrefix(bytes, 0xFF, 0xFE),
        littleEndian: true,
      );
    case TextEncoding.utf16Be:
      return _decodeUtf16(
        _withoutPrefix(bytes, 0xFE, 0xFF),
        littleEndian: false,
      );
    case TextEncoding.gbk:
    case TextEncoding.gb2312:
      return fast_gbk.GbkCodec(allowMalformed: true).decode(bytes);
    case TextEncoding.big5:
      return Big5.decode(bytes);
    case TextEncoding.unknown:
      throw const FormatException('必须指定编码');
  }
}

String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
  final units = <int>[];
  for (var index = 0; index + 1 < bytes.length; index += 2) {
    units.add(
      littleEndian
          ? bytes[index] | (bytes[index + 1] << 8)
          : (bytes[index] << 8) | bytes[index + 1],
    );
  }
  return String.fromCharCodes(units);
}

int _textScore(String text) {
  var score = 0;
  for (final unit in text.runes.take(12000)) {
    if (unit == 0xFFFD) {
      score -= 80;
    } else if (unit == 0 ||
        (unit < 32 && unit != 9 && unit != 10 && unit != 13)) {
      score -= 20;
    } else if (unit >= 0x4E00 && unit <= 0x9FFF) {
      score += 3;
    } else if ((unit >= 32 && unit <= 126) || unit == 10 || unit == 13) {
      score += 1;
    }
  }
  const simplified = '这们为书长门风后发国个里时来开无东与过话说读';
  const traditional = '這們為書長門風後發國個裡時來開無東與過話說讀';
  for (final rune in simplified.runes) {
    score += _countRune(text, rune) * 4;
  }
  for (final rune in traditional.runes) {
    score += _countRune(text, rune) * 4;
  }
  return score;
}

int _countRune(String text, int rune) {
  var count = 0;
  for (final value in text.runes.take(12000)) {
    if (value == rune) count++;
  }
  return count;
}

bool _startsWith(Uint8List bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var index = 0; index < prefix.length; index++) {
    if (bytes[index] != prefix[index]) return false;
  }
  return true;
}

bool _isStructurallyValidBig5(Uint8List bytes) {
  var index = 0;
  while (index < bytes.length) {
    final first = bytes[index];
    if (first <= 0x7F) {
      index++;
      continue;
    }
    if (first < 0x81 || first > 0xFE || index + 1 >= bytes.length) {
      return false;
    }
    final second = bytes[index + 1];
    final validTrail =
        (second >= 0x40 && second <= 0x7E) ||
        (second >= 0xA1 && second <= 0xFE);
    if (!validTrail) return false;
    index += 2;
  }
  return true;
}

Uint8List _withoutPrefix(Uint8List bytes, int first, int second) {
  return bytes.length >= 2 && bytes[0] == first && bytes[1] == second
      ? bytes.sublist(2)
      : bytes;
}

String _stripBom(String value) =>
    value.startsWith('\uFEFF') ? value.substring(1) : value;
