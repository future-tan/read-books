import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:epub_plus/epub_plus.dart';
import 'package:image/image.dart' as image;
import 'package:path/path.dart' as path;

import '../models/epub_import.dart';

enum EpubFailureKind { damaged, encrypted }

class EpubParseException implements Exception {
  const EpubParseException(this.kind);

  final EpubFailureKind kind;
}

class EpubImportService {
  Future<EpubParseResult> parse({
    required String filePath,
    required String fallbackTitle,
  }) async {
    final payload = await Isolate.run(
      () => _parseEpub(filePath: filePath, fallbackTitle: fallbackTitle),
    );
    final error = payload['error'] as String?;
    if (error != null) {
      throw EpubParseException(
        error == EpubFailureKind.encrypted.name
            ? EpubFailureKind.encrypted
            : EpubFailureKind.damaged,
      );
    }

    final chapterMaps = (payload['chapters']! as List)
        .cast<Map<String, Object?>>();
    return EpubParseResult(
      title: payload['title']! as String,
      author: payload['author']! as String,
      description: payload['description'] as String?,
      language: payload['language'] as String?,
      chapters: [
        for (final chapter in chapterMaps)
          EpubChapterData(
            chapterIndex: chapter['chapterIndex']! as int,
            title: chapter['title']! as String,
            sourceHref: chapter['sourceHref']! as String,
            epubCfi: chapter['epubCfi'] as String?,
          ),
      ],
      coverJpeg: payload['coverJpeg'] as Uint8List?,
    );
  }
}

Future<Map<String, Object?>> _parseEpub({
  required String filePath,
  required String fallbackTitle,
}) async {
  try {
    final bytes = await File(filePath).readAsBytes();
    final validation = _validateArchive(bytes);
    if (validation != null) return {'error': validation.name};

    final book = await EpubReader.openBook(bytes);
    final metadata = book.schema?.package?.metadata;
    final title = _clean(book.title) ?? fallbackTitle;
    final author = _clean(book.author) ?? '未知作者';
    final description = _clean(metadata?.description);
    final language = metadata?.languages
        .map(_clean)
        .whereType<String>()
        .firstOrNull;

    List<EpubChapterData> chapters;
    try {
      chapters = _chaptersFromNavigation(book.getChapters());
    } on Object {
      chapters = const [];
    }
    if (chapters.isEmpty) chapters = _chaptersFromSpine(book);
    if (chapters.isEmpty) {
      final firstContent = book.content?.html.keys.firstOrNull ?? '/';
      chapters = [
        EpubChapterData(chapterIndex: 0, title: '正文', sourceHref: firstContent),
      ];
    }

    final coverJpeg = await _readCoverAsJpeg(book);
    return {
      'title': title,
      'author': author,
      'description': description,
      'language': language,
      'chapters': [
        for (final chapter in chapters)
          <String, Object?>{
            'chapterIndex': chapter.chapterIndex,
            'title': chapter.title,
            'sourceHref': chapter.sourceHref,
            'epubCfi': chapter.epubCfi,
          },
      ],
      'coverJpeg': coverJpeg,
    };
  } on Object {
    return {'error': EpubFailureKind.damaged.name};
  }
}

EpubFailureKind? _validateArchive(Uint8List bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    final mimetype = archive.findFile('mimetype');
    final container = archive.findFile('META-INF/container.xml');
    if (mimetype == null || container == null) {
      return EpubFailureKind.damaged;
    }
    final type = utf8.decode(mimetype.content, allowMalformed: true).trim();
    if (type != 'application/epub+zip') return EpubFailureKind.damaged;

    final encryption = archive.findFile('META-INF/encryption.xml');
    if (encryption == null) return null;
    final xml = utf8.decode(encryption.content, allowMalformed: true);
    final algorithms = RegExp(
      r'''EncryptionMethod\s+[^>]*Algorithm\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).allMatches(xml).map((match) => match.group(1)!).toList();
    const supportedFontObfuscation = {
      'http://www.idpf.org/2008/embedding',
      'http://ns.adobe.com/pdf/enc#RC',
    };
    if (algorithms.isEmpty ||
        algorithms.any(
          (algorithm) => !supportedFontObfuscation.contains(algorithm),
        )) {
      return EpubFailureKind.encrypted;
    }
    return null;
  } on Object {
    return EpubFailureKind.damaged;
  }
}

List<EpubChapterData> _chaptersFromNavigation(List<EpubChapterRef> roots) {
  final result = <EpubChapterData>[];

  void append(EpubChapterRef chapter) {
    final href = _clean(chapter.contentFileName);
    if (href != null) {
      result.add(
        EpubChapterData(
          chapterIndex: result.length,
          title: _clean(chapter.title) ?? _titleFromHref(href, result.length),
          sourceHref: href,
        ),
      );
    }
    for (final child in chapter.subChapters) {
      append(child);
    }
  }

  for (final root in roots) {
    append(root);
  }
  return result;
}

List<EpubChapterData> _chaptersFromSpine(EpubBookRef book) {
  final package = book.schema?.package;
  final items = package?.manifest?.items ?? const <EpubManifestItem>[];
  final hrefById = <String, String>{};
  for (final item in items) {
    final id = _clean(item.id);
    final href = _clean(item.href);
    if (id == null || href == null) continue;
    hrefById[id] = href;
  }
  final result = <EpubChapterData>[];
  for (final item in package?.spine?.items ?? const <EpubSpineItemRef>[]) {
    final href = hrefById[item.idRef];
    if (href == null) continue;
    result.add(
      EpubChapterData(
        chapterIndex: result.length,
        title: _titleFromHref(href, result.length),
        sourceHref: href,
      ),
    );
  }
  return result;
}

Future<Uint8List?> _readCoverAsJpeg(EpubBookRef book) async {
  image.Image? cover;
  try {
    cover = await book.readCover();
  } on Object {
    cover = null;
  }

  if (cover == null) {
    try {
      final package = book.schema?.package;
      final metaCoverId = package?.metadata?.metaItems
          .where((item) => item.name?.toLowerCase() == 'cover')
          .map((item) => item.content)
          .whereType<String>()
          .firstOrNull;
      final coverItem = package?.manifest?.items.where((item) {
        final properties =
            item.properties?.toLowerCase().split(' ') ?? const [];
        return properties.contains('cover-image') || item.id == metaCoverId;
      }).firstOrNull;
      final href = coverItem?.href;
      final imageRef = href == null ? null : book.content?.images[href];
      final raw = await imageRef?.readContentAsBytes();
      if (raw != null) cover = image.decodeImage(Uint8List.fromList(raw));
    } on Object {
      cover = null;
    }
  }
  if (cover == null) return null;
  try {
    return Uint8List.fromList(image.encodeJpg(cover, quality: 88));
  } on Object {
    return null;
  }
}

String? _clean(String? value) {
  final cleaned = value?.trim();
  return cleaned == null || cleaned.isEmpty ? null : cleaned;
}

String _titleFromHref(String href, int index) {
  final decoded = Uri.decodeFull(href.split('#').first);
  final basename = path.basenameWithoutExtension(decoded).trim();
  return basename.isEmpty ? '第 ${index + 1} 章' : basename;
}
