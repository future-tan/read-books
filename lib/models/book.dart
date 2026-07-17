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
    this.lastReadAt,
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
    );
  }
}
