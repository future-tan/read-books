import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../models/book.dart';
import '../providers/bookshelf_provider.dart';
import '../services/text_encoding_service.dart';
import '../utils/formatters.dart';
import '../widgets/book_cover_image.dart';

class BookDetailPage extends ConsumerWidget {
  const BookDetailPage({super.key, required this.bookId});
  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(bookshelfControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('书籍详情')),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => const Center(child: Text('详情加载失败')),
        data: (books) {
          final book = books.where((item) => item.id == bookId).firstOrNull;
          if (book == null) return const Center(child: Text('书籍已不存在'));
          return _DetailBody(book: book);
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerStatefulWidget {
  const _DetailBody({required this.book});
  final Book book;

  @override
  ConsumerState<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends ConsumerState<_DetailBody> {
  bool _working = false;

  Future<void> _reparse([TextEncoding encoding = TextEncoding.unknown]) async {
    if (_working) return;
    setState(() => _working = true);
    await ref
        .read(bookshelfControllerProvider.notifier)
        .parseBook(widget.book.id, encoding: encoding);
    if (mounted) setState(() => _working = false);
  }

  Future<void> _selectEncoding() async {
    final selected = await showModalBottomSheet<TextEncoding>(
      context: context,
      backgroundColor: AppColors.paperRaised,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('选择文本编码'),
              subtitle: Text('重新解析后会按原全书百分比恢复位置'),
            ),
            for (final encoding in TextEncoding.values)
              if (encoding != TextEncoding.utf8Bom)
                ListTile(
                  title: Text(encoding.label),
                  trailing:
                      TextEncoding.fromId(widget.book.encoding) == encoding
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.amberDark,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, encoding),
                ),
          ],
        ),
      ),
    );
    if (selected != null) await _reparse(selected);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书籍'),
        content: Text('确定删除《${widget.book.name}》及其阅读记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(bookshelfControllerProvider.notifier)
        .deleteBook(widget.book);
    if (mounted) context.go('/');
  }

  void _continueReading() {
    if (widget.book.fileType == BookFileType.epub) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('EPUB 阅读功能正在开发中。')));
      return;
    }
    context.push('/reader/${widget.book.id}');
  }

  String _date(DateTime? value) {
    if (value == null) return '尚未阅读';
    return '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final status = switch (book.parseStatus) {
      BookParseStatus.pending => '等待解析',
      BookParseStatus.parsing => '正在解析',
      BookParseStatus.ready => '解析完成',
      BookParseStatus.failed => '解析失败',
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: BookCoverImage(book: book, width: 108, height: 150),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    book.author?.trim().isNotEmpty == true
                        ? book.author!
                        : '未知作者',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${book.fileType.name.toUpperCase()} · ${formatFileSize(book.fileSize)}',
                  ),
                  const SizedBox(height: 4),
                  Text('阅读进度 ${(book.progress * 100).toStringAsFixed(1)}%'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: book.isReady ? _continueReading : null,
                    child: const Text('继续阅读'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              _InfoRow(label: '文件类型', value: book.fileType.name.toUpperCase()),
              _InfoRow(
                label: '作者',
                value: book.author?.trim().isNotEmpty == true
                    ? book.author!
                    : '未知作者',
              ),
              if (book.fileType == BookFileType.txt)
                _InfoRow(
                  label: '文本编码',
                  value: TextEncoding.fromId(book.encoding).label,
                ),
              _InfoRow(label: '解析状态', value: status),
              if (book.fileType == BookFileType.txt)
                _InfoRow(label: '字符数', value: '${book.totalCharacters}'),
              _InfoRow(label: '章节数', value: '${book.totalChapters}'),
              if (book.description?.trim().isNotEmpty == true)
                _InfoRow(label: '描述', value: book.description!),
              if (book.language?.trim().isNotEmpty == true)
                _InfoRow(label: '语言', value: book.language!),
              _InfoRow(label: '导入时间', value: _date(book.createdAt)),
              _InfoRow(
                label: '最近阅读',
                value: _date(book.lastReadAt),
                isLast: true,
              ),
            ],
          ),
        ),
        if (book.parseError != null) ...[
          const SizedBox(height: 12),
          Text(
            '解析提示：${book.parseError}',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 18),
        if (book.fileType == BookFileType.txt) ...[
          OutlinedButton.icon(
            onPressed: _working ? null : _selectEncoding,
            icon: const Icon(Icons.translate_rounded),
            label: const Text('重新选择编码'),
          ),
          OutlinedButton.icon(
            onPressed: _working ? null : _reparse,
            icon: _working
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: const Text('自动检测并重新解析'),
          ),
        ],
        TextButton.icon(
          onPressed: _working ? null : _delete,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('删除书籍'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Text(label),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
      if (!isLast) const Divider(height: 1),
    ],
  );
}
