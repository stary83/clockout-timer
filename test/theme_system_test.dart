import 'package:clockout_timer/data/appearance_store.dart';
import 'package:clockout_timer/data/local_appearance_repository.dart';
import 'package:clockout_timer/theme/app_palette.dart';
import 'package:clockout_timer/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('defaults are System, Teal and Rounded', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppearanceRepository(prefs);

    expect(repo.themeMode, AppThemeMode.system);
    expect(repo.palette, AppPalette.teal);
    expect(repo.visualStyle, AppVisualStyle.rounded);
  });

  test('existing saved theme mode is kept and new settings default', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'clockout_timer_theme_mode': AppThemeMode.dark.index,
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppearanceRepository(prefs);

    expect(repo.themeMode, AppThemeMode.dark);
    expect(repo.palette, AppPalette.teal);
    expect(repo.visualStyle, AppVisualStyle.rounded);
  });

  test('unknown stored palette and style fall back safely', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'clockout_timer_theme_palette': 'not-a-palette',
      'clockout_timer_design_style': 'not-a-style',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppearanceRepository(prefs);

    expect(repo.palette, AppPalette.teal);
    expect(repo.visualStyle, AppVisualStyle.rounded);
  });

  test('palette and style persist by stable id', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppearanceRepository(prefs);

    await repo.setThemeMode(AppThemeMode.light);
    await repo.setPalette(AppPalette.rose);
    await repo.setVisualStyle(AppVisualStyle.crisp);

    final reloaded = LocalAppearanceRepository(prefs);
    expect(reloaded.themeMode, AppThemeMode.light);
    expect(reloaded.palette, AppPalette.rose);
    expect(reloaded.visualStyle, AppVisualStyle.crisp);
    expect(prefs.getString('clockout_timer_theme_palette'), 'rose');
    expect(prefs.getString('clockout_timer_design_style'), 'crisp');
  });

  test('every palette has distinct, contrasting light and dark schemes', () {
    final lightPrimaries = <int>{};
    final darkPrimaries = <int>{};

    for (final palette in AppPalette.values) {
      for (final brightness in Brightness.values) {
        final scheme = palette.colorScheme(brightness);
        expect(scheme.brightness, brightness);
        expect(scheme.primary, isNot(scheme.onPrimary));
        expect(scheme.surface, isNot(scheme.onSurface));
        expect(scheme.error, isNot(scheme.onError));
        expect(scheme.secondaryContainer, isNot(scheme.onSecondaryContainer));
      }
      lightPrimaries.add(
        palette.colorScheme(Brightness.light).primary.toARGB32(),
      );
      darkPrimaries.add(
        palette.colorScheme(Brightness.dark).primary.toARGB32(),
      );
    }

    expect(AppPalette.values.first, AppPalette.teal);
    expect(AppPalette.fallback, AppPalette.teal);
    expect(lightPrimaries.length, AppPalette.values.length);
    expect(darkPrimaries.length, AppPalette.values.length);
  });

  test('theme data wires component themes for every palette and style', () {
    for (final palette in AppPalette.values) {
      for (final style in AppVisualStyle.values) {
        for (final brightness in Brightness.values) {
          final theme = buildAppTheme(
            palette: palette,
            brightness: brightness,
            style: style,
          );
          final scheme = palette.colorScheme(brightness);
          final radius = style == AppVisualStyle.rounded ? 20.0 : 10.0;

          expect(theme.colorScheme, scheme);
          expect(theme.scaffoldBackgroundColor, scheme.surface);
          expect(theme.appBarTheme.backgroundColor, scheme.surface);
          expect(
            theme.dialogTheme.backgroundColor,
            scheme.surfaceContainerHigh,
          );
          expect(
            theme.bottomSheetTheme.backgroundColor,
            scheme.surfaceContainerLow,
          );
          expect(theme.chipTheme.selectedColor, scheme.secondaryContainer);
          expect(theme.chipTheme.checkmarkColor, scheme.onSecondaryContainer);
          expect(theme.inputDecorationTheme.fillColor, isNotNull);
          expect(theme.dividerTheme.color, scheme.outlineVariant);
          expect(theme.progressIndicatorTheme.color, scheme.primary);
          expect(
            (theme.cardTheme.shape! as RoundedRectangleBorder).borderRadius,
            BorderRadius.circular(radius),
          );
          expect(theme.filledButtonTheme.style?.shape, isNotNull);
          expect(theme.outlinedButtonTheme.style?.shape, isNotNull);
          expect(theme.textButtonTheme.style?.shape, isNotNull);
        }
      }
    }
  });
}
