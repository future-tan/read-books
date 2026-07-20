import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../models/book.dart';
import '../models/chapter.dart';
import '../models/reader_settings.dart';
import '../models/reading_progress.dart';
import '../providers/bookshelf_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../services/text_encoding_service.dart';
import '../widgets/reader_settings_panel.dart';

class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({super.key, required this.bookId});

  final String bookId;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage>
    with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _readerViewportKey = GlobalKey();
  final Map<int, GlobalKey> _chunkKeys = {};
  Timer? _saveTimer;
  int? _chapterIndex;
  int? _restoredChapterId;
  int? _activeContentChapterId;
  List<String>? _activeChunks;
  List<int> _activeChunkOffsets = const [];
  ReadingProgress? _pendingRestoreProgress;
  double _chapterProgress = 0;
  bool _canPop = false;
  bool _switchingChapter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveProgressInBackground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _switchingChapter) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : _scrollController.offset / max;
    if ((next - _chapterProgress).abs() > 0.001 && mounted) {
      setState(() => _chapterProgress = next.clamp(0, 1));
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 800),
      _saveProgressInBackground,
    );
  }

  void _saveProgressInBackground() {
    unawaited(_saveProgress().then<void>((_) {}));
  }

  Book? _currentBook() {
    return ref
        .read(bookshelfControllerProvider)
        .value
        ?.where((book) => book.id == widget.bookId)
        .firstOrNull;
  }

  List<BookChapter>? _currentChapters() =>
      ref.read(bookChaptersProvider(widget.bookId)).value;

  ChapterContentRequest _contentRequest(Book book, BookChapter chapter) => (
    filePath: book.filePath,
    encoding: book.encoding,
    chapterId: chapter.id,
    startOffset: chapter.startOffset,
    endOffset: chapter.endOffset,
  );

  void _prepareChunkLayout(int chapterId, List<String> chunks) {
    if (_activeContentChapterId == chapterId &&
        identical(_activeChunks, chunks)) {
      return;
    }
    _activeContentChapterId = chapterId;
    _activeChunks = chunks;
    _chunkKeys.clear();
    final offsets = <int>[];
    var offset = 0;
    for (final chunk in chunks) {
      offsets.add(offset);
      offset += chunk.length;
    }
    _activeChunkOffsets = offsets;
  }

  int _visibleChapterCharacterOffset(BookChapter chapter) {
    final chunks = _activeChunks;
    if (_activeContentChapterId != chapter.id ||
        chunks == null ||
        chunks.isEmpty) {
      return (chapter.length * _chapterProgress).round().clamp(
        0,
        chapter.length,
      );
    }
    final viewportBox = _readerViewportKey.currentContext?.findRenderObject();
    if (viewportBox is! RenderBox || !viewportBox.hasSize) {
      return (chapter.length * _chapterProgress).round().clamp(
        0,
        chapter.length,
      );
    }
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final viewportBottom = viewportTop + viewportBox.size.height;
    // 使用视口顶部首个可见文本块估算字符锚点，比整章滚动百分比更稳定。
    ({int index, double top, double height})? firstVisible;
    for (final entry in _chunkKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (bottom <= viewportTop || top >= viewportBottom) continue;
      if (firstVisible == null || top < firstVisible.top) {
        firstVisible = (index: entry.key, top: top, height: box.size.height);
      }
    }
    if (firstVisible == null || firstVisible.index >= chunks.length) {
      return (chapter.length * _chapterProgress).round().clamp(
        0,
        chapter.length,
      );
    }
    final fraction = firstVisible.height <= 0
        ? 0.0
        : ((viewportTop - firstVisible.top) / firstVisible.height).clamp(
            0.0,
            1.0,
          );
    final offset =
        _activeChunkOffsets[firstVisible.index] +
        (chunks[firstVisible.index].length * fraction).round();
    return offset.clamp(0, chapter.length);
  }

  Future<ReadingProgress?> _saveProgress() async {
    _saveTimer?.cancel();
    final book = _currentBook();
    final chapters = _currentChapters();
    if (book == null || chapters == null || chapters.isEmpty) return null;
    final index = (_chapterIndex ?? 0).clamp(0, chapters.length - 1);
    final chapter = chapters[index];
    final withinChapter = _visibleChapterCharacterOffset(chapter);
    final progress = chapter.length == 0 ? 0.0 : withinChapter / chapter.length;
    final characterOffset = chapter.startOffset + withinChapter;
    final bookProgress = book.totalCharacters == 0
        ? 0.0
        : characterOffset / book.totalCharacters;
    final readingProgress = ReadingProgress(
      bookId: book.id,
      chapterId: chapter.id,
      chapterIndex: chapter.chapterIndex,
      characterOffset: characterOffset,
      chapterProgress: progress,
      bookProgress: bookProgress.clamp(0.0, 1.0).toDouble(),
      scrollOffset: _scrollController.hasClients ? _scrollController.offset : 0,
      updatedAt: DateTime.now(),
    );
    await ref
        .read(bookshelfControllerProvider.notifier)
        .saveReadingProgress(readingProgress);
    return readingProgress;
  }

  int _resolveChapterIndex(
    Book book,
    List<BookChapter> chapters,
    ReadingProgress progress,
  ) {
    if (progress.chapterId != null) {
      final byId = chapters.indexWhere((item) => item.id == progress.chapterId);
      if (byId >= 0) return byId;
    }
    if (progress.characterOffset > 0) {
      final byCharacter = chapters.indexWhere(
        (item) =>
            progress.characterOffset >= item.startOffset &&
            progress.characterOffset < item.endOffset,
      );
      if (byCharacter >= 0) return byCharacter;
    }
    if (progress.chapterIndex >= 0 && progress.chapterIndex < chapters.length) {
      return progress.chapterIndex;
    }
    if (progress.bookProgress > 0 && book.totalCharacters > 0) {
      final target = (book.totalCharacters * progress.bookProgress).round();
      final byBookProgress = chapters.indexWhere(
        (item) => target >= item.startOffset && target < item.endOffset,
      );
      if (byBookProgress >= 0) return byBookProgress;
    }
    return 0;
  }

  void _restorePosition(
    Book book,
    BookChapter chapter,
    ReadingProgress progress,
    List<String> chunks,
  ) {
    if (_restoredChapterId == chapter.id) return;
    _restoredChapterId = chapter.id;
    _switchingChapter = true;
    var withinChapter = (chapter.length * progress.chapterProgress).round();
    var hasCharacterAnchor = false;
    if (progress.characterOffset >= chapter.startOffset &&
        progress.characterOffset <= chapter.endOffset &&
        chapter.length > 0) {
      withinChapter = progress.characterOffset - chapter.startOffset;
      hasCharacterAnchor =
          progress.characterOffset > 0 || progress.chapterId == chapter.id;
    } else if (progress.chapterProgress <= 0 &&
        progress.bookProgress > 0 &&
        book.totalCharacters > 0 &&
        chapter.length > 0) {
      final target = (book.totalCharacters * progress.bookProgress).round();
      withinChapter = target - chapter.startOffset;
      hasCharacterAnchor = true;
    }
    withinChapter = withinChapter.clamp(0, chapter.length);
    _chapterProgress = chapter.length == 0 ? 0 : withinChapter / chapter.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        _switchingChapter = false;
        return;
      }
      final offset = hasCharacterAnchor || _chapterProgress > 0
          ? _chapterProgress * _scrollController.position.maxScrollExtent
          : progress.scrollOffset;
      _scrollController.jumpTo(
        math.min(offset, _scrollController.position.maxScrollExtent),
      );
      // 首次跳转让目标文本块进入布局范围，下一帧再按块内字符位置精确校准。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients && chunks.isNotEmpty) {
          _refineCharacterRestore(chapter, chunks, withinChapter);
        }
        _pendingRestoreProgress = null;
        _switchingChapter = false;
      });
    });
  }

  void _refineCharacterRestore(
    BookChapter chapter,
    List<String> chunks,
    int withinChapter,
  ) {
    if (_activeContentChapterId != chapter.id ||
        _activeChunkOffsets.length != chunks.length) {
      return;
    }
    var targetIndex = 0;
    for (var index = 1; index < _activeChunkOffsets.length; index++) {
      if (_activeChunkOffsets[index] > withinChapter) break;
      targetIndex = index;
    }
    final textBox = _chunkKeys[targetIndex]?.currentContext?.findRenderObject();
    final viewportBox = _readerViewportKey.currentContext?.findRenderObject();
    if (textBox is! RenderBox ||
        !textBox.hasSize ||
        viewportBox is! RenderBox ||
        !viewportBox.hasSize) {
      return;
    }
    final chunk = chunks[targetIndex];
    final localOffset = withinChapter - _activeChunkOffsets[targetIndex];
    final fraction = chunk.isEmpty
        ? 0.0
        : (localOffset / chunk.length).clamp(0.0, 1.0);
    final textTop = textBox.localToGlobal(Offset.zero).dy;
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final delta = textTop - viewportTop + textBox.size.height * fraction;
    final target = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(target);
  }

  Future<void> _jumpToChapter(
    int index,
    List<BookChapter> chapters, {
    double progress = 0,
  }) async {
    if (index < 0 || index >= chapters.length) return;
    await _saveProgress();
    if (!mounted) return;
    final book = _currentBook();
    if (book == null) return;
    final chapter = chapters[index];
    final targetProgress = progress.clamp(0.0, 1.0).toDouble();
    final characterOffset =
        chapter.startOffset + (chapter.length * targetProgress).round();
    final readingProgress = ReadingProgress(
      bookId: book.id,
      chapterId: chapter.id,
      chapterIndex: chapter.chapterIndex,
      characterOffset: characterOffset,
      chapterProgress: targetProgress,
      bookProgress: book.totalCharacters == 0
          ? 0
          : characterOffset / book.totalCharacters,
      scrollOffset: 0,
      updatedAt: DateTime.now(),
    );
    await ref
        .read(bookshelfControllerProvider.notifier)
        .saveReadingProgress(readingProgress);
    if (!mounted) return;
    setState(() {
      _chapterIndex = index;
      _chapterProgress = targetProgress;
      _restoredChapterId = null;
      _pendingRestoreProgress = readingProgress;
      _switchingChapter = true;
      _activeContentChapterId = null;
      _activeChunks = null;
      _activeChunkOffsets = const [];
      _chunkKeys.clear();
    });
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

  Future<void> _openDirectory(
    List<BookChapter> chapters,
    int currentIndex,
  ) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paperRaised,
      builder: (context) =>
          _DirectorySheet(chapters: chapters, currentIndex: currentIndex),
    );
    if (selected != null && mounted) {
      await _jumpToChapter(selected, chapters);
    }
  }

  Future<void> _openEncodingPicker(Book book) async {
    final selected = await showModalBottomSheet<TextEncoding>(
      context: context,
      backgroundColor: AppColors.paperRaised,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('重新选择文本编码'),
              subtitle: Text('将重新解码并生成目录，阅读百分比会保留'),
            ),
            for (final encoding in TextEncoding.values)
              if (encoding != TextEncoding.utf8Bom)
                ListTile(
                  title: Text(encoding.label),
                  trailing: TextEncoding.fromId(book.encoding) == encoding
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.amberDark,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, encoding),
                ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    await _saveProgress();
    await ref
        .read(bookshelfControllerProvider.notifier)
        .parseBook(book.id, encoding: selected);
    if (!mounted) return;
    setState(() {
      _chapterIndex = null;
      _restoredChapterId = null;
    });
  }

  Future<void> _openSettings(ReaderSettings settings) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paperRaised,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final latest =
              ref.watch(readerSettingsControllerProvider).value ?? settings;
          return ReaderSettingsPanel(
            settings: latest,
            onFontSizeChanged: (value) {
              unawaited(_changeFontSize(value));
            },
            onNightModeChanged: (value) {
              unawaited(_changeNightMode(value));
            },
          );
        },
      ),
    );
  }

  Future<void> _changeFontSize(double value) async {
    final saved = await _saveProgress();
    if (!mounted) return;
    _pendingRestoreProgress = saved;
    _restoredChapterId = null;
    _switchingChapter = true;
    await ref
        .read(readerSettingsControllerProvider.notifier)
        .setFontSize(value);
  }

  Future<void> _changeNightMode(bool value) async {
    await _saveProgress();
    await ref
        .read(readerSettingsControllerProvider.notifier)
        .setNightMode(value);
  }

  void _prefetch(Book book, List<BookChapter> chapters, int index) {
    for (final target in [index - 1, index + 1]) {
      if (target >= 0 && target < chapters.length) {
        unawaited(
          ref.read(
            chapterContentProvider(
              _contentRequest(book, chapters[target]),
            ).future,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(bookshelfControllerProvider);
    final settings =
        ref.watch(readerSettingsControllerProvider).value ??
        const ReaderSettings();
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
        if (!book.isReady) return _buildParsingState(book, settings);
        final chaptersAsync = ref.watch(bookChaptersProvider(book.id));
        final progressAsync = ref.watch(readingProgressProvider(book.id));
        return chaptersAsync.when(
          loading: () => _ReaderShell.loading(book: book, settings: settings),
          error: (error, stackTrace) => const _ReaderError(message: '目录加载失败'),
          data: (chapters) {
            if (chapters.isEmpty) {
              return const _ReaderError(message: '这本书没有可阅读内容');
            }
            final progress =
                progressAsync.value ??
                ReadingProgress(bookId: book.id, updatedAt: DateTime.now());
            _chapterIndex ??= _resolveChapterIndex(book, chapters, progress);
            final index = _chapterIndex!.clamp(0, chapters.length - 1);
            final chapter = chapters[index];
            final contentAsync = ref.watch(
              chapterContentProvider(_contentRequest(book, chapter)),
            );
            if (contentAsync.hasValue) {
              final chunks = contentAsync.requireValue;
              _prepareChunkLayout(chapter.id, chunks);
              final pending = _pendingRestoreProgress;
              final restoreProgress = pending?.chapterId == chapter.id
                  ? pending!
                  : progress;
              _restorePosition(book, chapter, restoreProgress, chunks);
              _prefetch(book, chapters, index);
            }
            return _buildReader(
              book,
              settings,
              chapters,
              index,
              chapter,
              contentAsync,
            );
          },
        );
      },
    );
  }

  Widget _buildParsingState(Book book, ReaderSettings settings) {
    final failed = book.parseStatus == BookParseStatus.failed;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: _requestPop),
        title: Text(book.name),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!failed) const CircularProgressIndicator(),
              if (failed) const Icon(Icons.warning_amber_rounded, size: 52),
              const SizedBox(height: 20),
              Text(failed ? '解析失败' : '正在识别编码并生成目录…'),
              if (failed) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => _openEncodingPicker(book),
                  child: const Text('选择编码后重试'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReader(
    Book book,
    ReaderSettings settings,
    List<BookChapter> chapters,
    int index,
    BookChapter chapter,
    AsyncValue<List<String>> contentAsync,
  ) {
    final isNight = settings.isNightMode;
    final background = isNight ? AppColors.night : AppColors.readingPaper;
    final foreground = isNight ? const Color(0xFFE7E3DB) : AppColors.ink;
    final muted = isNight ? const Color(0xFFAAA59D) : AppColors.muted;
    final characterOffset =
        chapter.startOffset + (chapter.length * _chapterProgress).round();
    final bookProgress = book.totalCharacters == 0
        ? 0.0
        : characterOffset / book.totalCharacters;

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_requestPop());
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
          title: Column(
            children: [
              Text(
                chapter.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${index + 1} / ${chapters.length}',
                style: TextStyle(fontSize: 10, color: muted),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '目录',
              onPressed: () => _openDirectory(chapters, index),
              icon: const Icon(Icons.format_list_bulleted_rounded),
            ),
            IconButton(
              tooltip: '阅读设置',
              onPressed: () => _openSettings(settings),
              icon: const Icon(Icons.text_fields_rounded),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'encoding') unawaited(_openEncodingPicker(book));
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'encoding',
                  child: Text(
                    '重新选择编码（${TextEncoding.fromId(book.encoding).label}）',
                  ),
                ),
              ],
            ),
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
                  data: (chunks) => SizedBox.expand(
                    key: _readerViewportKey,
                    child: Scrollbar(
                      controller: _scrollController,
                      child: ListView.builder(
                        key: ValueKey(chapter.id),
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 80),
                        itemCount: chunks.isEmpty ? 1 : chunks.length,
                        cacheExtent: 900,
                        addAutomaticKeepAlives: false,
                        itemBuilder: (context, chunkIndex) => Padding(
                          padding: EdgeInsets.only(
                            bottom: chunkIndex == chunks.length - 1 ? 0 : 12,
                          ),
                          child: KeyedSubtree(
                            key: _chunkKeys.putIfAbsent(
                              chunkIndex,
                              GlobalKey.new,
                            ),
                            child: SelectionArea(
                              child: Text(
                                chunks.isEmpty ? '本章暂无内容。' : chunks[chunkIndex],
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
                ),
              ),
              Container(
                color: background,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: index > 0
                              ? () => _jumpToChapter(index - 1, chapters)
                              : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                          label: const Text('上一章'),
                        ),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: _chapterProgress,
                            minHeight: 4,
                            color: AppColors.amber,
                            backgroundColor: muted.withValues(alpha: 0.25),
                          ),
                        ),
                        TextButton(
                          onPressed: index + 1 < chapters.length
                              ? () => _jumpToChapter(index + 1, chapters)
                              : null,
                          child: const Row(
                            children: [
                              Text('下一章'),
                              Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          '本章 ${(_chapterProgress * 100).round()}%',
                          style: TextStyle(color: muted, fontSize: 11),
                        ),
                        const Spacer(),
                        Text(
                          '全书 ${(bookProgress * 100).clamp(0, 100).toStringAsFixed(1)}%',
                          style: TextStyle(color: muted, fontSize: 11),
                        ),
                      ],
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

class _DirectorySheet extends StatefulWidget {
  const _DirectorySheet({required this.chapters, required this.currentIndex});
  final List<BookChapter> chapters;
  final int currentIndex;

  @override
  State<_DirectorySheet> createState() => _DirectorySheetState();
}

class _DirectorySheetState extends State<_DirectorySheet> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController(
      initialScrollOffset: math.max(0, widget.currentIndex * 52.0 - 140),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              title: const Text(
                '目录',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('共 ${widget.chapters.length} 章'),
              trailing: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: _controller,
                itemExtent: 52,
                itemCount: widget.chapters.length,
                itemBuilder: (context, index) {
                  final selected = index == widget.currentIndex;
                  return ListTile(
                    selected: selected,
                    selectedColor: AppColors.amberDark,
                    selectedTileColor: AppColors.amber.withValues(alpha: 0.1),
                    leading: SizedBox(
                      width: 34,
                      child: Text('${index + 1}', textAlign: TextAlign.right),
                    ),
                    title: Text(
                      widget.chapters[index].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: selected
                        ? const Icon(Icons.menu_book_rounded, size: 18)
                        : null,
                    onTap: () => Navigator.pop(context, index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReaderShell extends StatelessWidget {
  const _ReaderShell.loading({required this.book, required this.settings});
  final Book book;
  final ReaderSettings settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(book.name)),
    body: const Center(child: CircularProgressIndicator()),
  );
}

class _ReaderError extends StatelessWidget {
  const _ReaderError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Center(child: Text(message)),
  );
}

class _ContentError extends StatelessWidget {
  const _ContentError({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Text(
        '本章读取失败，请尝试重新选择文本编码。',
        textAlign: TextAlign.center,
        style: TextStyle(color: color),
      ),
    ),
  );
}
