import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models/book.dart';
import 'txt_reader_service.dart';

class ImportCancelledException implements Exception {}

class ImportException implements Exception {
  const ImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

class FileImportService {
  FileImportService({TxtReaderService? txtReaderService})
    : _txtReaderService = txtReaderService ?? TxtReaderService();

  final TxtReaderService _txtReaderService;

  Future<Book> pickAndImport(List<Book> existingBooks) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['txt'],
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

    final source = File(sourcePath);
    final extension = selected.extension?.toLowerCase();
    if (extension != 'txt') {
      throw const ImportException('第一阶段仅支持 TXT 文件。');
    }

    final displayName = _withoutTxtExtension(selected.name);
    final isDuplicate = existingBooks.any(
      (book) => book.name.toLowerCase() == displayName.toLowerCase(),
    );
    if (isDuplicate) {
      throw const ImportException('该文件已经导入。');
    }

    late final int fileSize;
    try {
      fileSize = await _txtReaderService.validateUtf8File(sourcePath);
    } on FormatException {
      throw const ImportException('暂时无法读取该文件，请使用 UTF-8 编码的 TXT 文件。');
    }

    final documents = await getApplicationDocumentsDirectory();
    final booksDirectory = Directory(
      '${documents.path}${Platform.pathSeparator}books',
    );
    if (!await booksDirectory.exists()) {
      await booksDirectory.create(recursive: true);
    }

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final localPath = '${booksDirectory.path}${Platform.pathSeparator}$id.txt';
    await source.copy(localPath);

    return Book(
      id: id,
      name: displayName,
      filePath: localPath,
      fileSize: fileSize,
      progress: 0,
      scrollOffset: 0,
      createdAt: DateTime.now(),
      coverIndex: (id.hashCode.abs() % 4) + 1,
    );
  }

  String _withoutTxtExtension(String name) {
    return name.toLowerCase().endsWith('.txt')
        ? name.substring(0, name.length - 4)
        : name;
  }
}
