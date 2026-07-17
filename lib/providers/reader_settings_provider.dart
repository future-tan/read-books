import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/reader_settings.dart';
import '../services/reader_settings_service.dart';

final readerSettingsServiceProvider = Provider(
  (ref) => ReaderSettingsService(),
);

final readerSettingsControllerProvider =
    AsyncNotifierProvider<ReaderSettingsController, ReaderSettings>(
      ReaderSettingsController.new,
    );

final bookContentProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  filePath,
) async {
  final bytes = await File(filePath).readAsBytes();
  final content = utf8.decode(bytes, allowMalformed: false);
  return content.startsWith('\uFEFF') ? content.substring(1) : content;
});

class ReaderSettingsController extends AsyncNotifier<ReaderSettings> {
  @override
  Future<ReaderSettings> build() {
    return ref.read(readerSettingsServiceProvider).load();
  }

  Future<void> setFontSize(double value) async {
    final current = state.value ?? const ReaderSettings();
    final updated = current.copyWith(fontSize: value.clamp(14, 30));
    await ref.read(readerSettingsServiceProvider).save(updated);
    state = AsyncData(updated);
  }

  Future<void> setNightMode(bool value) async {
    final current = state.value ?? const ReaderSettings();
    final updated = current.copyWith(isNightMode: value);
    await ref.read(readerSettingsServiceProvider).save(updated);
    state = AsyncData(updated);
  }
}
