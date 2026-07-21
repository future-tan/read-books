import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as image;

Uint8List buildEpubFixture({
  String? title = '测试 EPUB',
  String? author = '测试作者',
  bool includeCover = true,
  bool corruptCover = false,
  bool emptyNavigation = false,
  String? encryptionAlgorithm,
}) {
  final archive = Archive();
  archive.addFile(
    ArchiveFile.noCompress(
      'mimetype',
      'application/epub+zip'.length,
      utf8.encode('application/epub+zip'),
    ),
  );
  archive.addFile(
    ArchiveFile.string('META-INF/container.xml', '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
  );
  if (encryptionAlgorithm != null) {
    archive.addFile(
      ArchiveFile.string('META-INF/encryption.xml', '''<?xml version="1.0"?>
<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container"
  xmlns:enc="http://www.w3.org/2001/04/xmlenc#">
  <enc:EncryptedData>
    <enc:EncryptionMethod Algorithm="${_xml(encryptionAlgorithm)}"/>
  </enc:EncryptedData>
</encryption>'''),
    );
  }

  final metadata = StringBuffer()
    ..writeln('<dc:identifier id="book-id">fixture-book</dc:identifier>');
  if (title != null) metadata.writeln('<dc:title>${_xml(title)}</dc:title>');
  if (author != null) {
    metadata.writeln('<dc:creator opf:role="aut">${_xml(author)}</dc:creator>');
  }
  metadata
    ..writeln('<dc:language>zh-CN</dc:language>')
    ..writeln('<dc:description>用于测试导入流程</dc:description>');
  if (includeCover) {
    metadata.writeln('<meta name="cover" content="cover-image"/>');
  }

  archive.addFile(
    ArchiveFile.string(
      'OEBPS/content.opf',
      '''<?xml version="1.0" encoding="UTF-8"?>
<package version="2.0" unique-identifier="book-id"
  xmlns="http://www.idpf.org/2007/opf">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/"
    xmlns:opf="http://www.idpf.org/2007/opf">
    $metadata
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="chapter-1" href="chapter1.xhtml" media-type="application/xhtml+xml"/>
    <item id="chapter-2" href="chapter2.xhtml" media-type="application/xhtml+xml"/>
    ${includeCover ? '<item id="cover-image" href="cover.png" media-type="image/png"/>' : ''}
  </manifest>
  <spine toc="ncx">
    <itemref idref="chapter-1"/>
    <itemref idref="chapter-2"/>
  </spine>
</package>''',
    ),
  );
  archive.addFile(
    ArchiveFile.string(
      'OEBPS/toc.ncx',
      '''<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head><meta name="dtb:uid" content="fixture-book"/></head>
  <docTitle><text>${_xml(title ?? '未命名')}</text></docTitle>
  <navMap>
    ${emptyNavigation ? '' : '''
    <navPoint id="chapter-1" playOrder="1">
      <navLabel><text>第一章</text></navLabel>
      <content src="chapter1.xhtml"/>
      <navPoint id="chapter-1-part" playOrder="2">
        <navLabel><text>第一节</text></navLabel>
        <content src="chapter1.xhtml#part"/>
      </navPoint>
    </navPoint>
    <navPoint id="chapter-2" playOrder="3">
      <navLabel><text>第二章</text></navLabel>
      <content src="chapter2.xhtml"/>
    </navPoint>'''}
  </navMap>
</ncx>''',
    ),
  );
  archive.addFile(
    ArchiveFile.string(
      'OEBPS/chapter1.xhtml',
      '<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>第一章</h1><p id="part">正文</p></body></html>',
    ),
  );
  archive.addFile(
    ArchiveFile.string(
      'OEBPS/chapter2.xhtml',
      '<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>第二章</h1></body></html>',
    ),
  );
  if (includeCover) {
    final coverBytes = corruptCover
        ? <int>[0, 1, 2, 3]
        : image.encodePng(
            image.Image(width: 8, height: 12)
              ..clear(image.ColorRgb8(230, 165, 60)),
          );
    archive.addFile(ArchiveFile.bytes('OEBPS/cover.png', coverBytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String _xml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
