import 'package:shared_preferences/shared_preferences.dart';

import '../models/reader_settings.dart';

class ReaderSettingsService {
  static const _fontSizeKey = 'reader_font_size';
  static const _nightModeKey = 'reader_night_mode';

  Future<ReaderSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    return ReaderSettings(
      fontSize: preferences.getDouble(_fontSizeKey) ?? 18,
      isNightMode: preferences.getBool(_nightModeKey) ?? false,
    );
  }

  Future<void> save(ReaderSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setDouble(_fontSizeKey, settings.fontSize),
      preferences.setBool(_nightModeKey, settings.isNightMode),
    ]);
  }
}
