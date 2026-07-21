import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme.dart';
import '../models/reader_settings.dart';
import '../providers/reader_settings_provider.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(readerSettingsControllerProvider);
    final settings = settingsAsync.value ?? const ReaderSettings();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.readingPaper,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.amber,
                    foregroundColor: Colors.white,
                    child: Icon(Icons.auto_stories_rounded),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '墨卷阅读',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text('离线 · 无广告 · 数据留在设备'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SettingsCard(
              children: [
                ListTile(
                  leading: const Icon(Icons.format_size_rounded),
                  title: const Text('默认字号'),
                  subtitle: const Text('阅读正文的默认文字大小'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '减小字号',
                        onPressed: settings.fontSize <= 14
                            ? null
                            : () => ref
                                  .read(
                                    readerSettingsControllerProvider.notifier,
                                  )
                                  .setFontSize(settings.fontSize - 1),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      SizedBox(
                        width: 32,
                        child: Text(
                          settings.fontSize.round().toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: '增大字号',
                        onPressed: settings.fontSize >= 30
                            ? null
                            : () => ref
                                  .read(
                                    readerSettingsControllerProvider.notifier,
                                  )
                                  .setFontSize(settings.fontSize + 1),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, indent: 56),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('默认夜间模式'),
                  subtitle: const Text('深灰背景与柔和浅色文字'),
                  value: settings.isNightMode,
                  onChanged: (value) => ref
                      .read(readerSettingsControllerProvider.notifier)
                      .setNightMode(value),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _SettingsCard(
              children: [
                ListTile(
                  leading: Icon(Icons.folder_outlined),
                  title: Text('文件管理'),
                  subtitle: Text('TXT 文件与阅读进度保存在本机'),
                ),
                Divider(height: 1, indent: 56),
                ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('关于应用'),
                  subtitle: Text('第一阶段 · 仅支持 UTF-8 TXT'),
                  trailing: Text('v1.0.0'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.paperRaised,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
