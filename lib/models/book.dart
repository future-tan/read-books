enum BookFileType {
  txt,
  epub;

  static BookFileType fromId(String? value) =>
      values.firstWhere((type) => type.name == value, orElse: () => txt);
}

class Book {
  const Book({
    required this.id,
    required this.name,
    required this.filePath,
    required this.fileSize,
    required this.progress,
    required this.scrollOffset,
    required this.createdAt,
    required this.coverIndex,
    this.encoding = 'unknown',
    this.totalCharacters = 0,
    this.totalChapters = 0,
    this.parseStatus = BookParseStatus.pending,
    this.parseError,
    this.lastReadAt,
    this.fileType = BookFileType.txt,
    this.author,
    this.coverPath,
    this.description,
    this.language,
    this.fileHash,
  });

  final String id;
  final String name;
  final String filePath;
  final int fileSize;
  final double progress;
  final double scrollOffset;
  final DateTime createdAt;
  final DateTime? lastReadAt;
  final int coverIndex;
  final String encoding;
  final int totalCharacters;
  final int totalChapters;
  final BookParseStatus parseStatus;
  final String? parseError;
  final BookFileType fileType;
  final String? author;
  final String? coverPath;
  final String? description;
  final String? language;
  final String? fileHash;

  bool get isReady => parseStatus == BookParseStatus.ready;

  Book copyWith({
    String? id,
    String? name,
    String? filePath,
    int? fileSize,
    double? progress,
    double? scrollOffset,
    DateTime? createdAt,
    DateTime? lastReadAt,
    int? coverIndex,
    String? encoding,
    int? totalCharacters,
    int? totalChapters,
    BookParseStatus? parseStatus,
    String? parseError,
    bool clearParseError = false,
    BookFileType? fileType,
    String? author,
    String? coverPath,
    String? description,
    String? language,
    String? fileHash,
    bool clearAuthor = false,
    bool clearCoverPath = false,
    bool clearDescription = false,
    bool clearLanguage = false,
    bool clearFileHash = false,
  }) {
    return Book(
      id: id ?? this.id,
      name: name ?? this.name,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      progress: progress ?? this.progress,
      scrollOffset: scrollOffset ?? this.scrollOffset,
      createdAt: createdAt ?? this.createdAt,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      coverIndex: coverIndex ?? this.coverIndex,
      encoding: encoding ?? this.encoding,
      totalCharacters: totalCharacters ?? this.totalCharacters,
      totalChapters: totalChapters ?? this.totalChapters,
      parseStatus: parseStatus ?? this.parseStatus,
      parseError: clearParseError ? null : parseError ?? this.parseError,
      fileType: fileType ?? this.fileType,
      author: clearAuthor ? null : author ?? this.author,
      coverPath: clearCoverPath ? null : coverPath ?? this.coverPath,
      description: clearDescription ? null : description ?? this.description,
      language: clearLanguage ? null : language ?? this.language,
      fileHash: clearFileHash ? null : fileHash ?? this.fileHash,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'filePath': filePath,
    'fileSize': fileSize,
    'progress': progress,
    'scrollOffset': scrollOffset,
    'createdAt': createdAt.toIso8601String(),
    'lastReadAt': lastReadAt?.toIso8601String(),
    'coverIndex': coverIndex,
    'encoding': encoding,
    'totalCharacters': totalCharacters,
    'totalChapters': totalChapters,
    'parseStatus': parseStatus.name,
    'parseError': parseError,
    'fileType': fileType.name,
    'author': author,
    'coverPath': coverPath,
    'description': description,
    'language': language,
    'fileHash': fileHash,
  };

  factory Book.fromJson(Map<String, Object?> json) {
    return Book(
      id: json['id']! as String,
      name: json['name']! as String,
      filePath: json['filePath']! as String,
      fileSize: json['fileSize']! as int,
      progress: (json['progress']! as num).toDouble(),
      scrollOffset: (json['scrollOffset']! as num).toDouble(),
      createdAt: DateTime.parse(json['createdAt']! as String),
      lastReadAt: json['lastReadAt'] == null
          ? null
          : DateTime.parse(json['lastReadAt']! as String),
      coverIndex: (json['coverIndex'] as int?) ?? 1,
      encoding: (json['encoding'] as String?) ?? 'unknown',
      totalCharacters: (json['totalCharacters'] as int?) ?? 0,
      totalChapters: (json['totalChapters'] as int?) ?? 0,
      parseStatus: BookParseStatus.values.firstWhere(
        (status) => status.name == json['parseStatus'],
        orElse: () => BookParseStatus.pending,
      ),
      parseError: json['parseError'] as String?,
      fileType: BookFileType.fromId(json['fileType'] as String?),
      author: json['author'] as String?,
      coverPath: json['coverPath'] as String?,
      description: json['description'] as String?,
      language: json['language'] as String?,
      fileHash: json['fileHash'] as String?,
    );
  }
}

enum BookParseStatus { pending, parsing, ready, failed }
