import 'package:clockout_timer/data/appearance_store.dart';
import 'package:clockout_timer/data/local_appearance_repository.dart';
import 'package:clockout_timer/theme/app_palette.dart';
import 'package:clockout_timer/theme/app_theme.dart';
import 'package:clockout_timer/ui/widgets/theme_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

void main() {
  testWidgets('theme selection highlights immediately and persists', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    ChoiceChip chip(String label) =>
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label));
    ThemeMode? appThemeMode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;

    await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
    expect(find.text('Appearance'), findsOneWidget);
    expect(chip('System').selected, isTrue);
    expect(chip('Light').selected, isFalse);
    expect(chip('Dark').selected, isFalse);

    final prefs = await SharedPreferences.getInstance();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.pumpAndSettle();
    // Highlight changes immediately while the sheet stays open.
    expect(find.text('Appearance'), findsOneWidget);
    expect(chip('Dark').selected, isTrue);
    expect(chip('System').selected, isFalse);
    expect(chip('Light').selected, isFalse);
    expect(appThemeMode(), ThemeMode.dark);
    expect(LocalAppearanceRepository(prefs).themeMode, AppThemeMode.dark);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Light'));
    await tester.pumpAndSettle();
    expect(chip('Light').selected, isTrue);
    expect(chip('Dark').selected, isFalse);
    expect(appThemeMode(), ThemeMode.light);
    expect(LocalAppearanceRepository(prefs).themeMode, AppThemeMode.light);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.pumpAndSettle();
    expect(chip('Dark').selected, isTrue);
    expect(LocalAppearanceRepository(prefs).themeMode, AppThemeMode.dark);

    // Close and reopen: the stored selection is highlighted.
    await tester.tapAt(const Offset(10, 20));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsNothing);
    await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
    expect(chip('Dark').selected, isTrue);
    expect(chip('Light').selected, isFalse);

    await tester.tap(find.widgetWithText(ChoiceChip, 'System'));
    await tester.pumpAndSettle();
    expect(chip('System').selected, isTrue);
    expect(appThemeMode(), ThemeMode.system);
    expect(LocalAppearanceRepository(prefs).themeMode, AppThemeMode.system);
  });

  testWidgets('palette and design style apply immediately and persist', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    final prefs = await SharedPreferences.getInstance();

    await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
    expect(find.text('Appearance'), findsOneWidget);
    expect(
      app().theme!.colorScheme.primary,
      AppPalette.teal.colorScheme(Brightness.light).primary,
    );
    expect(
      tester
          .widget<ThemePaletteCard>(
            find.byKey(const ValueKey<String>('theme-palette-teal')),
          )
          .selected,
      isTrue,
    );

    // Pick a different palette: the open sheet and theme update at once.
    final indigoCard = find.byKey(
      const ValueKey<String>('theme-palette-indigo'),
    );
    await tester.ensureVisible(indigoCard);
    await tester.tap(indigoCard);
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(
      app().theme!.colorScheme.primary,
      AppPalette.indigo.colorScheme(Brightness.light).primary,
    );
    expect(LocalAppearanceRepository(prefs).palette, AppPalette.indigo);
    expect(tester.widget<ThemePaletteCard>(indigoCard).selected, isTrue);
    expect(find.text(AppPalette.indigo.description), findsOneWidget);

    // Pick the crisp design style: corner radius changes immediately.
    final crispChip = find.byKey(const ValueKey<String>('design-style-crisp'));
    await tester.ensureVisible(crispChip);
    await tester.tap(crispChip);
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(LocalAppearanceRepository(prefs).visualStyle, AppVisualStyle.crisp);
    expect((tester.widget<ChoiceChip>(crispChip)).selected, isTrue);
    final crispBorder = app().theme!.cardTheme.shape! as RoundedRectangleBorder;
    expect(crispBorder.borderRadius, BorderRadius.circular(10));

    // Switching to Dark keeps the selected palette and style.
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Dark'));
    await tester.pumpAndSettle();
    expect(app().themeMode, ThemeMode.dark);
    expect(
      app().darkTheme!.colorScheme.primary,
      AppPalette.indigo.colorScheme(Brightness.dark).primary,
    );
    expect(
      (app().darkTheme!.cardTheme.shape! as RoundedRectangleBorder)
          .borderRadius,
      BorderRadius.circular(10),
    );

    // Close and reopen: selections come from local storage.
    await tester.tapAt(const Offset(10, 20));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsNothing);
    await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
    expect(
      tester
          .widget<ThemePaletteCard>(
            find.byKey(const ValueKey<String>('theme-palette-indigo')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('design-style-crisp')),
          )
          .selected,
      isTrue,
    );
  });
}
