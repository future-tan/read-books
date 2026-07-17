import 'package:flutter/material.dart';

import '../app/theme.dart';

class EmptyBookshelf extends StatelessWidget {
  const EmptyBookshelf({super.key, required this.onImport});

  final VoidCallback onImport;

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
              '从手机中选择一本 UTF-8 编码的 TXT 小说，开始你的离线阅读。',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.add_rounded),
              label: const Text('导入 TXT 小说'),
            ),
          ],
        ),
      ),
    );
  }
}
