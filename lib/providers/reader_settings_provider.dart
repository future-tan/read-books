import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/reader_settings.dart';
import '../services/reader_settings_service.dart';
import '../services/txt_reader_service.dart';

final readerSettingsServiceProvider = Provider(
  (ref) => ReaderSettingsService(),
);

final readerSettingsControllerProvider =
    AsyncNotifierProvider<ReaderSettingsController, ReaderSettings>(
      ReaderSettingsController.new,
    );

final txtReaderServiceProvider = Provider((ref) => TxtReaderService());

final bookContentProvider = FutureProvider.autoDispose
    .family<List<String>, String>((ref, filePath) {
      return ref.read(txtReaderServiceProvider).loadChunks(filePath);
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
