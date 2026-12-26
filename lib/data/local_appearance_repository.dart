import 'package:shared_preferences/shared_preferences.dart';

import 'appearance_store.dart';

/// Local repository for appearance settings (theme mode).
class LocalAppearanceRepository {
  LocalAppearanceRepository(this._prefs);
  final SharedPreferences _prefs;

  static const String _themeModeKey = 'clockout_timer_theme_mode';

  AppThemeMode get themeMode {
    final index = _prefs.getInt(_themeModeKey) ?? 0;
    return AppThemeMode.values[index.clamp(0, AppThemeMode.values.length - 1)];
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    await _prefs.setInt(_themeModeKey, mode.index);
  }
}
