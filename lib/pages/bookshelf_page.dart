import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme.dart';
import '../models/book.dart';
import '../providers/bookshelf_provider.dart';
import '../services/file_import_service.dart';
import '../widgets/book_item.dart';
import '../widgets/empty_bookshelf.dart';

class BookshelfPage extends ConsumerStatefulWidget {
  const BookshelfPage({super.key});

  @override
  ConsumerState<BookshelfPage> createState() => _BookshelfPageState();
}

class _BookshelfPageState extends ConsumerState<BookshelfPage> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isImporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _importBook() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      await ref.read(bookshelfControllerProvider.notifier).importBook();
      if (mounted) _showMessage('小说已加入书架');
    } on ImportCancelledException {
      // 用户关闭系统文件选择器时无需显示错误提示。
    } on ImportException catch (error) {
      if (mounted) _showMessage(error.message);
    } on Object {
      if (mounted) _showMessage('导入失败，请稍后重试。');
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书籍'),
        content: Text('确定删除《${book.name}》吗？\n本地文件和阅读记录将同时清除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(bookshelfControllerProvider.notifier).deleteBook(book);
    if (mounted) _showMessage('已删除《${book.name}》');
  }

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(bookshelfControllerProvider);
    return Scaffold(
      body: SafeArea(
        child: booksAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _LoadError(
            onRetry: () => ref.invalidate(bookshelfControllerProvider),
          ),
          data: (books) {
            if (books.isEmpty) {
              return EmptyBookshelf(
                onImport: _importBook,
                isImporting: _isImporting,
              );
            }
            final filtered = books.where((book) {
              return book.name.toLowerCase().contains(_query.toLowerCase());
            }).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  child: TextField(
                    key: const ValueKey('bookshelf-search'),
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value.trim()),
                    decoration: const InputDecoration(
                      hintText: '搜索书名',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        sliver: SliverToBoxAdapter(
                          child: Row(
                            children: [
                              Text(
                                _query.isEmpty ? '最近阅读' : '搜索结果',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const Spacer(),
                              Text(
                                '${filtered.length} 本',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (filtered.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: Text('没有找到匹配的书籍')),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                          sliver: SliverGrid(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final book = filtered[index];
                              return BookItem(
                                book: book,
                                onTap: () {
                                  if (book.fileType == BookFileType.epub) {
                                    _showMessage('EPUB 阅读功能正在开发中。');
                                  } else {
                                    context.push('/reader/${book.id}');
                                  }
                                },
                                onDetails: () =>
                                    context.push('/book/${book.id}'),
                                onDelete: () => _confirmDelete(book),
                              );
                            }, childCount: filtered.length),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 0.62,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: booksAsync.value?.isNotEmpty == true
          ? FloatingActionButton.extended(
              tooltip: '导入 TXT / EPUB',
              onPressed: _isImporting ? null : _importBook,
              backgroundColor: AppColors.amber,
              foregroundColor: Colors.white,
              icon: _isImporting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_rounded),
              label: Text(_isImporting ? '正在导入…' : '导入 TXT / EPUB'),
            )
          : null,
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 44),
          const SizedBox(height: 12),
          const Text('书架加载失败'),
          TextButton(onPressed: onRetry, child: const Text('重新加载')),
        ],
      ),
    );
  }
}
