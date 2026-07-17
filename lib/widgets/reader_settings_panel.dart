import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/reader_settings.dart';

class ReaderSettingsPanel extends StatelessWidget {
  const ReaderSettingsPanel({
    super.key,
    required this.settings,
    required this.onFontSizeChanged,
    required this.onNightModeChanged,
  });

  final ReaderSettings settings;
  final ValueChanged<double> onFontSizeChanged;
  final ValueChanged<bool> onNightModeChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('阅读设置', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 24),
            Row(
              children: [
                const SizedBox(width: 72, child: Text('字号')),
                _RoundAction(
                  label: 'A−',
                  onPressed: settings.fontSize <= 14
                      ? null
                      : () => onFontSizeChanged(settings.fontSize - 1),
                ),
                Expanded(
                  child: Text(
                    settings.fontSize.round().toString(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                _RoundAction(
                  label: 'A+',
                  emphasized: true,
                  onPressed: settings.fontSize >= 30
                      ? null
                      : () => onFontSizeChanged(settings.fontSize + 1),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const SizedBox(width: 72, child: Text('主题')),
                Expanded(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('白天'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('夜间'),
                      ),
                    ],
                    selected: {settings.isNightMode},
                    onSelectionChanged: (selection) {
                      onNightModeChanged(selection.first);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.label,
    required this.onPressed,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        backgroundColor: emphasized ? AppColors.amber : const Color(0xFFF0ECE6),
        foregroundColor: emphasized ? Colors.white : AppColors.ink,
        shape: const CircleBorder(),
      ),
      child: Text(label),
    );
  }
}
