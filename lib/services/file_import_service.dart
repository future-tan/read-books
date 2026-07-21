import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models/book.dart';
import '../models/epub_import.dart';
import 'epub_import_service.dart';

class ImportCancelledException implements Exception {}

class ImportException implements Exception {
  const ImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PreparedBookImport {
  const PreparedBookImport({
    required this.book,
    required this.chapters,
    required this.cleanupPath,
  });

  final Book book;
  final List<EpubChapterData> chapters;
  final String cleanupPath;
}

class FileImportService {
  FileImportService({
    EpubImportService? epubImportService,
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _epubImportService = epubImportService ?? EpubImportService(),
       _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  final EpubImportService _epubImportService;
  final Future<Directory> Function() _documentsDirectoryProvider;

  Future<PreparedBookImport> pickAndPrepare(List<Book> existingBooks) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['txt', 'epub'],
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) {
      throw ImportCancelledException();
    }

    final selected = result.files.single;
    final sourcePath = selected.path;
    if (sourcePath == null) {
      throw const ImportException('无法读取所选文件，请重试。');
    }
    return prepareImport(
      sourcePath: sourcePath,
      displayFileName: selected.name,
      existingBooks: existingBooks,
    );
  }

  Future<PreparedBookImport> prepareImport({
    required String sourcePath,
    required List<Book> existingBooks,
    String? displayFileName,
    Directory? documentsDirectory,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const ImportException('所选文件不存在，无法导入。');
    }

    final selectedName = displayFileName ?? path.basename(sourcePath);
    final extension = path.extension(selectedName).toLowerCase();
    final fileType = switch (extension) {
      '.txt' => BookFileType.txt,
      '.epub' => BookFileType.epub,
      _ => throw const ImportException('仅支持 TXT 或 EPUB 文件。'),
    };
    final rawFallbackTitle = path.basenameWithoutExtension(selectedName).trim();
    final fallbackTitle = rawFallbackTitle.isEmpty ? '未命名书籍' : rawFallbackTitle;
    final fileHash = await _calculateSha256(sourcePath);
    final duplicate = existingBooks.any(
      (book) =>
          book.fileHash == fileHash ||
          (book.fileHash == null &&
              book.name.toLowerCase() == fallbackTitle.toLowerCase()),
    );
    if (duplicate) throw const ImportException('该文件已经导入。');

    final fileSize = await source.length();
    final documents = documentsDirectory ?? await _documentsDirectoryProvider();
    final booksDirectory = Directory(path.join(documents.path, 'books'));
    await booksDirectory.create(recursive: true);

    final id =
        '${DateTime.now().microsecondsSinceEpoch}-${fileHash.substring(0, 8)}';
    final bookDirectory = fileType == BookFileType.epub
        ? Directory(path.join(booksDirectory.path, id))
        : null;
    final localPath = fileType == BookFileType.epub
        ? path.join(bookDirectory!.path, 'book.epub')
        : path.join(booksDirectory.path, '$id.txt');
    final cleanupPath = bookDirectory?.path ?? localPath;

    try {
      if (bookDirectory != null) await bookDirectory.create(recursive: true);
      await source.copy(localPath);

      if (fileType == BookFileType.txt) {
        return PreparedBookImport(
          book: Book(
            id: id,
            name: fallbackTitle,
            filePath: localPath,
            fileSize: fileSize,
            progress: 0,
            scrollOffset: 0,
            createdAt: DateTime.now(),
            coverIndex: (id.hashCode.abs() % 4) + 1,
            parseStatus: BookParseStatus.pending,
            fileHash: fileHash,
          ),
          chapters: const [],
          cleanupPath: cleanupPath,
        );
      }

      final parsed = await _epubImportService.parse(
        filePath: localPath,
        fallbackTitle: fallbackTitle,
      );
      String? coverPath;
      if (parsed.coverJpeg != null) {
        final cover = File(path.join(bookDirectory!.path, 'cover.jpg'));
        await cover.writeAsBytes(parsed.coverJpeg!, flush: true);
        coverPath = cover.path;
      }
      return PreparedBookImport(
        book: Book(
          id: id,
          name: parsed.title,
          filePath: localPath,
          fileSize: fileSize,
          progress: 0,
          scrollOffset: 0,
          createdAt: DateTime.now(),
          coverIndex: (id.hashCode.abs() % 4) + 1,
          parseStatus: BookParseStatus.ready,
          fileType: BookFileType.epub,
          author: parsed.author,
          coverPath: coverPath,
          description: parsed.description,
          language: parsed.language,
          totalChapters: parsed.chapters.length,
          fileHash: fileHash,
        ),
        chapters: parsed.chapters,
        cleanupPath: cleanupPath,
      );
    } on EpubParseException catch (error) {
      await _deletePath(cleanupPath);
      if (error.kind == EpubFailureKind.encrypted) {
        throw const ImportException('该 EPUB 可能包含当前版本不支持的加密内容。');
      }
      throw const ImportException('该 EPUB 文件可能已损坏，无法导入。');
    } on ImportException {
      await _deletePath(cleanupPath);
      rethrow;
    } on Object {
      await _deletePath(cleanupPath);
      throw const ImportException('导入失败，请稍后重试。');
    }
  }

  Future<void> rollback(PreparedBookImport prepared) {
    return _deletePath(prepared.cleanupPath);
  }
}

Future<String> _calculateSha256(String filePath) {
  return Isolate.run(() async {
    final digest = await sha256.bind(File(filePath).openRead()).first;
    return digest.toString();
  });
}

Future<void> _deletePath(String targetPath) async {
  final type = await FileSystemEntity.type(targetPath);
  if (type == FileSystemEntityType.directory) {
    await Directory(targetPath).delete(recursive: true);
  } else if (type == FileSystemEntityType.file) {
    await File(targetPath).delete();
  }
}
