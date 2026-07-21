import 'dart:io';

import 'package:flutter/material.dart';

import '../models/book.dart';

class BookCoverImage extends StatelessWidget {
  const BookCoverImage({
    super.key,
    required this.book,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final Book book;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      'assets/covers/cover_${book.coverIndex}.webp',
      width: width,
      height: height,
      fit: fit,
    );
    final coverPath = book.coverPath;
    if (coverPath == null || coverPath.isEmpty) return fallback;
    return Image.file(
      File(coverPath),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }
}
