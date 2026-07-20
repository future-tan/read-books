import 'dart:convert';
import 'dart:typed_data';

import 'package:dart3_big5/big5.dart';
import 'package:fast_gbk/fast_gbk.dart' as fast_gbk;
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/services/text_encoding_service.dart';

void main() {
  test('detects UTF-8 BOM before strict UTF-8', () {
    final bytes = Uint8List.fromList([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode('第一章 开始'),
    ]);

    final result = decodeTextBytes(bytes);

    expect(result.encoding, TextEncoding.utf8Bom);
    expect(result.text, '第一章 开始');
  });

  test('decodes UTF-16 little and big endian BOM files', () {
    final le = Uint8List.fromList([0xFF, 0xFE, 0x2D, 0x4E, 0x87, 0x65]);
    final be = Uint8List.fromList([0xFE, 0xFF, 0x4E, 0x2D, 0x65, 0x87]);

    expect(decodeTextBytes(le).text, '中文');
    expect(decodeTextBytes(le).encoding, TextEncoding.utf16Le);
    expect(decodeTextBytes(be).text, '中文');
    expect(decodeTextBytes(be).encoding, TextEncoding.utf16Be);
  });

  test('manually decodes GBK, GB2312 and Big5', () {
    const simplified = '第一章 长安故事';
    const traditional = '第一章 長安故事';
    final gbkBytes = Uint8List.fromList(fast_gbk.gbk.encode(simplified));
    final big5Bytes = Uint8List.fromList(Big5.encode(traditional));

    expect(
      decodeTextBytes(gbkBytes, forcedEncoding: TextEncoding.gbk).text,
      simplified,
    );
    expect(
      decodeTextBytes(gbkBytes, forcedEncoding: TextEncoding.gb2312).text,
      simplified,
    );
    expect(
      decodeTextBytes(big5Bytes, forcedEncoding: TextEncoding.big5).text,
      traditional,
    );
  });

  test('automatically distinguishes simplified GBK and traditional Big5', () {
    const simplified = '第一章 这是我们的长篇小说，故事从这里开始。';
    const traditional = '第一章 這是我們的長篇小說，故事從這裡開始。';

    final gbkResult = decodeTextBytes(
      Uint8List.fromList(fast_gbk.gbk.encode(simplified)),
    );
    final big5Result = decodeTextBytes(
      Uint8List.fromList(Big5.encode(traditional)),
    );

    expect(gbkResult.text, simplified);
    expect(gbkResult.encoding, anyOf(TextEncoding.gbk, TextEncoding.gb2312));
    expect(big5Result.text, traditional);
    expect(big5Result.encoding, TextEncoding.big5);
  });

  test('skips Big5 decoding when GBK contains an invalid Big5 trail byte', () {
    const content = '这是我们的长篇小说，梼的故事从这里开始。';
    final result = decodeTextBytes(
      Uint8List.fromList(fast_gbk.gbk.encode(content)),
    );

    expect(result.text, content);
    expect(result.encoding, anyOf(TextEncoding.gbk, TextEncoding.gb2312));
  });

  test('rejects implausible binary data so the UI can request an encoding', () {
    final bytes = Uint8List.fromList([
      0x81,
      0x30,
      0x81,
      0x30,
      0x00,
      0x01,
      0x02,
    ]);

    expect(() => decodeTextBytes(bytes), throwsFormatException);
  });
}
