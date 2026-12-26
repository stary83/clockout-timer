import 'package:clockout_timer/data/appearance_store.dart';
import 'package:clockout_timer/data/local_appearance_repository.dart';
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
}
