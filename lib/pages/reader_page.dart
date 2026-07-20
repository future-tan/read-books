import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../models/book.dart';
import '../models/reader_chapter.dart';
import '../models/reader_location.dart';
import '../models/reader_settings.dart';
import '../providers/bookshelf_provider.dart';
import '../providers/reader_engine_provider.dart';
import '../providers/reader_settings_provider.dart';
import '../reader/reader_engine.dart';
import '../services/text_encoding_service.dart';
import '../widgets/reader_settings_panel.dart';

const eagerReaderChapterCharacterLimit = 40000;

bool shouldVirtualizeReaderChapter(int characterCount) =>
    characterCount > eagerReaderChapterCharacterLimit;

class ReaderPage extends ConsumerStatefulWidget {
  const ReaderPage({super.key, required this.bookId});

  final String bookId;

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage>
    with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _chapterProgressNotifier = ValueNotifier(0);
  final GlobalKey _readerViewportKey = GlobalKey();
  final Map<int, GlobalKey> _chunkKeys = {};

  Timer? _saveTimer;
  ReaderEngine? _engine;
  Future<void>? _opening;
  String? _openedBookId;
  List<ReaderChapter> _chapters = const [];
  List<String> _chunks = const [];
  ReaderLocation? _location;
  int? _chapterIndex;
  String? _restoredChapterId;
  String? _activeContentChapterId;
  List<String>? _activeChunks;
  List<int> _activeChunkOffsets = const [];
  ReaderLocation? _pendingRestoreLocation;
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
    _chapterProgressNotifier.dispose();
    final engine = _engine;
    if (engine != null) {
      unawaited(engine.close());
    }
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _switchingChapter) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : _scrollController.offset / max;
    if ((next - _chapterProgress).abs() > 0.001) {
      _chapterProgress = next.clamp(0, 1);
      _chapterProgressNotifier.value = _chapterProgress;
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

  void _ensureReaderOpen(Book book) {
    if (_openedBookId == book.id && _opening != null) return;
    _openedBookId = book.id;
    _opening = _openReader(book);
  }

  Future<void> _openReader(Book book) async {
    await _engine?.close();
    final engine = ref.read(readerEngineProvider(book));
    _engine = engine;
    await engine.open(book);
    final chapters = await engine.getChapters();
    final location = await engine.getCurrentLocation();
    final index = _indexForLocation(chapters, location);
    final chunks = chapters.isEmpty
        ? const <String>[]
        : await engine.loadCurrentChapterContent();
    if (!mounted || _openedBookId != book.id) return;
    _chapters = chapters;
    _location = location;
    _chapterIndex = index;
    _chapterProgress = location.chapterProgress;
    _chapterProgressNotifier.value = _chapterProgress;
    _chunks = chunks;
    _restoredChapterId = null;
    if (chapters.isNotEmpty) {
      _prepareChunkLayout(chapters[index].id, chunks);
    }
  }

  int _indexForLocation(List<ReaderChapter> chapters, ReaderLocation location) {
    if (chapters.isEmpty) return 0;
    if (location.chapterId != null) {
      final byId = chapters.indexWhere(
        (chapter) => chapter.id == location.chapterId,
      );
      if (byId >= 0) return byId;
    }
    return location.chapterIndex.clamp(0, chapters.length - 1);
  }

  void _prepareChunkLayout(String chapterId, List<String> chunks) {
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

  int _visibleChapterCharacterOffset(ReaderChapter chapter) {
    final length = chapter.length ?? 0;
    final chunks = _activeChunks;
    if (_activeContentChapterId != chapter.id ||
        chunks == null ||
        chunks.isEmpty) {
      return (length * _chapterProgress).round().clamp(0, length);
    }
    final viewportBox = _readerViewportKey.currentContext?.findRenderObject();
    if (viewportBox is! RenderBox || !viewportBox.hasSize) {
      return (length * _chapterProgress).round().clamp(0, length);
    }
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
    final viewportBottom = viewportTop + viewportBox.size.height;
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
      return (length * _chapterProgress).round().clamp(0, length);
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
    return offset.clamp(0, length);
  }

  Future<ReaderLocation?> _saveProgress({bool refreshBooks = false}) async {
    _saveTimer?.cancel();
    final engine = _engine;
    final book = _currentBook();
    if (engine == null || book == null || _chapters.isEmpty) return null;
    final index = (_chapterIndex ?? 0).clamp(0, _chapters.length - 1);
    final chapter = _chapters[index];
    final startOffset = chapter.startOffset ?? 0;
    final withinChapter = _visibleChapterCharacterOffset(chapter);
    final characterOffset = startOffset + withinChapter;
    final location = ReaderLocation(
      bookId: book.id,
      chapterId: chapter.id,
      chapterIndex: chapter.index,
      characterOffset: characterOffset,
      chapterHref: chapter.sourceHref,
      epubCfi: chapter.epubCfi,
      chapterProgress: _chapterProgress,
      bookProgress: book.totalCharacters == 0
          ? 0
          : (characterOffset / book.totalCharacters).clamp(0, 1).toDouble(),
      scrollOffset: _scrollController.hasClients ? _scrollController.offset : 0,
    );
    await engine.saveLocation(location);
    _location = location;
    if (refreshBooks) {
      await ref.read(bookshelfControllerProvider.notifier).refreshBooks();
    }
    return location;
  }

  void _restorePosition(
    ReaderChapter chapter,
    ReaderLocation location,
    List<String> chunks,
  ) {
    if (_restoredChapterId == chapter.id) return;
    _restoredChapterId = chapter.id;
    _switchingChapter = true;
    final length = chapter.length ?? 0;
    final startOffset = chapter.startOffset ?? 0;
    var withinChapter = (length * location.chapterProgress).round();
    var hasCharacterAnchor = false;
    final characterOffset = location.characterOffset;
    if (characterOffset != null &&
        characterOffset >= startOffset &&
        characterOffset <= startOffset + length &&
        length > 0) {
      withinChapter = characterOffset - startOffset;
      hasCharacterAnchor =
          characterOffset > 0 || location.chapterId == chapter.id;
    }
    withinChapter = withinChapter.clamp(0, length);
    _chapterProgress = length == 0 ? 0 : withinChapter / length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        _switchingChapter = false;
        return;
      }
      _chapterProgressNotifier.value = _chapterProgress;
      final offset = hasCharacterAnchor || _chapterProgress > 0
          ? _chapterProgress * _scrollController.position.maxScrollExtent
          : location.scrollOffset;
      _scrollController.jumpTo(
        math.min(offset, _scrollController.position.maxScrollExtent),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients && chunks.isNotEmpty) {
          _refineCharacterRestore(chapter, chunks, withinChapter);
        }
        _pendingRestoreLocation = null;
        _switchingChapter = false;
      });
    });
  }

  void _refineCharacterRestore(
    ReaderChapter chapter,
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

  Future<void> _jumpToChapter(int index) async {
    if (index < 0 || index >= _chapters.length) return;
    final engine = _engine;
    if (engine == null) return;
    await _saveProgress();
    await engine.goToChapter(_chapters[index].id);
    final location = await engine.getCurrentLocation();
    final chunks = await engine.loadCurrentChapterContent();
    if (!mounted) return;
    _chapterProgressNotifier.value = location.chapterProgress;
    setState(() {
      _chapterIndex = index;
      _location = location;
      _chapterProgress = location.chapterProgress;
      _chunks = chunks;
      _restoredChapterId = null;
      _pendingRestoreLocation = location;
      _switchingChapter = true;
      _activeContentChapterId = null;
      _activeChunks = null;
      _activeChunkOffsets = const [];
      _chunkKeys.clear();
      _prepareChunkLayout(_chapters[index].id, chunks);
    });
  }

  Future<void> _requestPop() async {
    await _saveProgress(refreshBooks: true);
    if (!mounted) return;
    setState(() => _canPop = true);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _openDirectory(int currentIndex) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paperRaised,
      builder: (context) =>
          _DirectorySheet(chapters: _chapters, currentIndex: currentIndex),
    );
    if (selected != null && mounted) await _jumpToChapter(selected);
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
      _openedBookId = null;
      _opening = null;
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
    final engine = _engine;
    if (!mounted || engine == null) return;
    _pendingRestoreLocation = saved;
    _restoredChapterId = null;
    _switchingChapter = true;
    final current =
        ref.read(readerSettingsControllerProvider).value ??
        const ReaderSettings();
    await engine.updateSettings(
      current.copyWith(fontSize: value.clamp(14, 30)),
    );
    ref.invalidate(readerSettingsControllerProvider);
    if (mounted) setState(() {});
  }

  Future<void> _changeNightMode(bool value) async {
    await _saveProgress();
    final engine = _engine;
    if (engine == null) return;
    final current =
        ref.read(readerSettingsControllerProvider).value ??
        const ReaderSettings();
    await engine.updateSettings(current.copyWith(isNightMode: value));
    ref.invalidate(readerSettingsControllerProvider);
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
        if (book == null) return const _ReaderError(message: '这本书已不存在');
        if (!book.isReady) return _buildParsingState(book);
        _ensureReaderOpen(book);
        return FutureBuilder<void>(
          future: _opening,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const _ReaderError(message: '阅读器加载失败');
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return _ReaderShell.loading(book: book);
            }
            if (_chapters.isEmpty) {
              return const _ReaderError(message: '这本书没有可阅读内容');
            }
            final index = (_chapterIndex ?? 0).clamp(0, _chapters.length - 1);
            final chapter = _chapters[index];
            _prepareChunkLayout(chapter.id, _chunks);
            final restoreLocation =
                _pendingRestoreLocation ??
                _location ??
                ReaderLocation(bookId: book.id);
            _restorePosition(chapter, restoreLocation, _chunks);
            return _buildReader(book, settings, index, chapter);
          },
        );
      },
    );
  }

  Widget _buildParsingState(Book book) {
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
    int index,
    ReaderChapter chapter,
  ) {
    final isNight = settings.isNightMode;
    final background = isNight ? AppColors.night : AppColors.readingPaper;
    final foreground = isNight ? const Color(0xFFE7E3DB) : AppColors.ink;
    final muted = isNight ? const Color(0xFFAAA59D) : AppColors.muted;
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
                '${index + 1} / ${_chapters.length}',
                style: TextStyle(fontSize: 10, color: muted),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '目录',
              onPressed: () => _openDirectory(index),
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
                child: SizedBox.expand(
                  key: _readerViewportKey,
                  child: Scrollbar(
                    controller: _scrollController,
                    child: _buildReaderContent(
                      chapter: chapter,
                      settings: settings,
                      foreground: foreground,
                    ),
                  ),
                ),
              ),
              Container(
                color: background,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ValueListenableBuilder<double>(
                  valueListenable: _chapterProgressNotifier,
                  builder: (context, progress, child) {
                    final characterOffset =
                        (chapter.startOffset ?? 0) +
                        ((chapter.length ?? 0) * progress).round();
                    final bookProgress = book.totalCharacters == 0
                        ? 0.0
                        : characterOffset / book.totalCharacters;
                    return Column(
                      children: [
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: index > 0
                                  ? () => _jumpToChapter(index - 1)
                                  : null,
                              icon: const Icon(Icons.chevron_left_rounded),
                              label: const Text('上一章'),
                            ),
                            Expanded(
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 4,
                                color: AppColors.amber,
                                backgroundColor: muted.withValues(alpha: 0.25),
                              ),
                            ),
                            TextButton(
                              onPressed: index + 1 < _chapters.length
                                  ? () => _jumpToChapter(index + 1)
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
                              '本章 ${(progress * 100).round()}%',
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
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReaderContent({
    required ReaderChapter chapter,
    required ReaderSettings settings,
    required Color foreground,
  }) {
    final style = TextStyle(
      color: foreground,
      fontSize: settings.fontSize,
      height: 1.85,
      letterSpacing: 0.25,
    );
    final characterCount =
        chapter.length ??
        _chunks.fold<int>(0, (total, chunk) => total + chunk.length);
    if (!shouldVirtualizeReaderChapter(characterCount)) {
      return SingleChildScrollView(
        key: ValueKey('eager-${chapter.id}'),
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 80),
        child: SelectionArea(
          child: Text(
            _chunks.isEmpty ? '本章暂无内容。' : _chunks.join(),
            style: style,
          ),
        ),
      );
    }
    return ListView.builder(
      key: ValueKey('virtual-${chapter.id}'),
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 80),
      itemCount: _chunks.isEmpty ? 1 : _chunks.length,
      cacheExtent: 900,
      addAutomaticKeepAlives: false,
      itemBuilder: (context, chunkIndex) => Padding(
        padding: EdgeInsets.only(
          bottom: chunkIndex == _chunks.length - 1 ? 0 : 12,
        ),
        child: KeyedSubtree(
          key: _chunkKeys.putIfAbsent(chunkIndex, GlobalKey.new),
          child: SelectionArea(
            child: Text(
              _chunks.isEmpty ? '本章暂无内容。' : _chunks[chunkIndex],
              style: style,
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectorySheet extends StatefulWidget {
  const _DirectorySheet({required this.chapters, required this.currentIndex});

  final List<ReaderChapter> chapters;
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
  const _ReaderShell.loading({required this.book});

  final Book book;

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
