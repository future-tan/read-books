import 'package:flutter/material.dart';

import '../app/theme.dart';

class EmptyBookshelf extends StatelessWidget {
  const EmptyBookshelf({
    super.key,
    required this.onImport,
    this.isImporting = false,
  });

  final VoidCallback onImport;
  final bool isImporting;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: const BoxDecoration(
                color: AppColors.readingPaper,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                size: 52,
                color: AppColors.amberDark,
              ),
            ),
            const SizedBox(height: 24),
            Text('暂无书籍', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              '从手机中选择 TXT 或 EPUB 书籍，加入你的离线书架。',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: isImporting ? null : onImport,
              icon: isImporting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_rounded),
              label: Text(isImporting ? '正在导入…' : '导入 TXT / EPUB'),
            ),
          ],
        ),
      ),
    );
  }
}
