class ReaderSettings {
  const ReaderSettings({this.fontSize = 18, this.isNightMode = false});

  final double fontSize;
  final bool isNightMode;

  ReaderSettings copyWith({double? fontSize, bool? isNightMode}) {
    return ReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      isNightMode: isNightMode ?? this.isNightMode,
    );
  }
}
