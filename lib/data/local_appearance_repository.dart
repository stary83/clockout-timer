import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'appearance_store.dart';

/// Local repository for appearance settings: theme mode, color palette and
/// visual style. Existing installs keep their saved theme mode; palette and
/// style default to Teal and Rounded when no value is stored.
class LocalAppearanceRepository {
  LocalAppearanceRepository(this._prefs);
  final SharedPreferences _prefs;

  static const String _themeModeKey = 'clockout_timer_theme_mode';
  static const String _paletteKey = 'clockout_timer_theme_palette';
  static const String _styleKey = 'clockout_timer_design_style';

  AppThemeMode get themeMode {
    final index = _prefs.getInt(_themeModeKey) ?? 0;
    return AppThemeMode.values[index.clamp(0, AppThemeMode.values.length - 1)];
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    await _prefs.setInt(_themeModeKey, mode.index);
  }

  AppPalette get palette => AppPalette.fromId(_prefs.getString(_paletteKey));

  Future<void> setPalette(AppPalette palette) async {
    await _prefs.setString(_paletteKey, palette.id);
  }

  AppVisualStyle get visualStyle =>
      AppVisualStyle.fromId(_prefs.getString(_styleKey));

  Future<void> setVisualStyle(AppVisualStyle style) async {
    await _prefs.setString(_styleKey, style.id);
  }
}
