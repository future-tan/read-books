import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../models/book.dart';
import '../models/reader_settings.dart';
import '../providers/bookshelf_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../widgets/reader_settings_panel.dart';

class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({super.key, required this.bookId});

  final String bookId;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  final ScrollController _scrollController = ScrollController();
  bool _restored = false;
  bool _canPop = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateProgress);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updateProgress)
      ..dispose();
    super.dispose();
  }

  void _updateProgress() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final next = maxExtent <= 0 ? 0.0 : _scrollController.offset / maxExtent;
    if ((next - _progress).abs() > 0.002 && mounted) {
      setState(() => _progress = next.clamp(0, 1));
    }
  }

  void _restorePosition(Book book) {
    if (_restored) return;
    _restored = true;
    _progress = book.progress;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final offset = math.min(
        book.scrollOffset,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.jumpTo(offset);
    });
  }

  Future<void> _saveProgress() async {
    if (!_scrollController.hasClients) return;
    await ref
        .read(bookshelfControllerProvider.notifier)
        .updateReadingProgress(
          bookId: widget.bookId,
          scrollOffset: _scrollController.offset,
          progress: _progress,
        );
  }

  Future<void> _requestPop() async {
    await _saveProgress();
    if (!mounted) return;
    setState(() => _canPop = true);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _openSettings(ReaderSettings settings) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: AppColors.paperRaised,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final latest =
              ref.watch(readerSettingsControllerProvider).value ?? settings;
          return ReaderSettingsPanel(
            settings: latest,
            onFontSizeChanged: (value) {
              ref
                  .read(readerSettingsControllerProvider.notifier)
                  .setFontSize(value);
            },
            onNightModeChanged: (value) {
              ref
                  .read(readerSettingsControllerProvider.notifier)
                  .setNightMode(value);
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(bookshelfControllerProvider);
    final settingsAsync = ref.watch(readerSettingsControllerProvider);

    return booksAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const _ReaderError(message: '无法打开这本书'),
      data: (books) {
        final book = books
            .where((item) => item.id == widget.bookId)
            .firstOrNull;
        if (book == null) {
          return const _ReaderError(message: '这本书已不存在');
        }
        final settings = settingsAsync.value ?? const ReaderSettings();
        final contentAsync = ref.watch(bookContentProvider(book.filePath));
        _restorePosition(book);
        return _buildReader(book, settings, contentAsync);
      },
    );
  }

  Widget _buildReader(
    Book book,
    ReaderSettings settings,
    AsyncValue<List<String>> contentAsync,
  ) {
    final isNight = settings.isNightMode;
    final background = isNight ? AppColors.night : AppColors.readingPaper;
    final foreground = isNight ? const Color(0xFFE7E3DB) : AppColors.ink;
    final muted = isNight ? const Color(0xFFAAA59D) : AppColors.muted;

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _requestPop();
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          foregroundColor: foreground,
          leading: IconButton(
            tooltip: '返回书架',
            onPressed: _requestPop,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            book.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            IconButton(
              tooltip: '阅读设置',
              onPressed: () => _openSettings(settings),
              icon: const Icon(Icons.text_fields_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: contentAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) =>
                      _ContentError(color: foreground),
                  data: (chunks) => Scrollbar(
                    controller: _scrollController,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 80),
                      itemCount: chunks.isEmpty ? 1 : chunks.length,
                      cacheExtent: 900,
                      addAutomaticKeepAlives: false,
                      itemBuilder: (context, index) => Padding(
                        padding: EdgeInsets.only(
                          bottom: index == chunks.length - 1 ? 0 : 12,
                        ),
                        child: SelectionArea(
                          child: Text(
                            chunks.isEmpty ? '这本书暂时没有内容。' : chunks[index],
                            style: TextStyle(
                              color: foreground,
                              fontSize: settings.fontSize,
                              height: 1.85,
                              letterSpacing: 0.25,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                color: background,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 4,
                          color: AppColors.amber,
                          backgroundColor: muted.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${(_progress * 100).round()}%',
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReaderError extends StatelessWidget {
  const _ReaderError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(child: Text(message)),
    );
  }
}

class _ContentError extends StatelessWidget {
  const _ContentError({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          '暂时无法读取该文件，请使用 UTF-8 编码的 TXT 文件。',
          textAlign: TextAlign.center,
          style: TextStyle(color: color),
        ),
      ),
    );
  }
}
