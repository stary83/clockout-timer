import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

Finder dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

void main() {
  testWidgets('create, edit, apply and delete presets from the sheet', (
    tester,
  ) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    await harness.tapFinder(tester, find.byTooltip('Presets'));
    expect(find.text('Presets'), findsWidgets);

    // Create a custom preset.
    await tester.tap(find.widgetWithText(TextButton, 'Add').last);
    await tester.pumpAndSettle();
    await tester.enterText(dialogField(0), 'Lunch');
    await tester.enterText(dialogField(1), '0');
    await tester.enterText(dialogField(2), '30');
    await tester.enterText(dialogField(3), '0');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Add 30 min at 1×'), findsOneWidget);

    // Edit name and action.
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit preset'), findsOneWidget);
    await tester.enterText(dialogField(0), 'Break');
    await tester.tap(find.text('Set time to this value'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Break'), findsOneWidget);
    expect(find.text('Set to 30 min at 1×'), findsOneWidget);

    // Apply while paused, with confirmation.
    await tester.tap(find.text('Break'));
    await tester.pumpAndSettle();
    expect(find.text('Apply preset "Break"?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();
    expect(find.text('00:30:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    // Create a second add preset and apply it while the main timer runs.
    await harness.tapFinder(tester, find.byTooltip('Presets'));
    await tester.tap(find.widgetWithText(TextButton, 'Add').last);
    await tester.pumpAndSettle();
    await tester.enterText(dialogField(0), 'Ten');
    await tester.enterText(dialogField(1), '0');
    await tester.enterText(dialogField(2), '10');
    await tester.enterText(dialogField(3), '0');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Add 10 min at 1×'), findsOneWidget);

    await tester.tapAt(const Offset(10, 20));
    await tester.pumpAndSettle();
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(minutes: 1));
    expect(find.text('00:29:00'), findsOneWidget);

    await harness.tapFinder(tester, find.byTooltip('Presets'));
    await tester.tap(find.text('Ten'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
    await tester.pumpAndSettle();
    expect(find.text('00:39:00'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    await harness.advance(tester, const Duration(minutes: 1));
    expect(find.text('00:38:00'), findsOneWidget);

    // Delete requires confirmation and persists.
    await harness.tapFinder(tester, find.byTooltip('Presets'));
    await tester.tap(find.byTooltip('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Delete preset?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Ten'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ten'), findsNothing);
    expect(find.text('Break'), findsOneWidget);

    await tester.tapAt(const Offset(10, 20));
    await tester.pumpAndSettle();
    await harness.tapFinder(tester, find.byTooltip('Presets'));
    expect(find.text('Ten'), findsNothing);
    expect(find.text('Break'), findsOneWidget);
  });
}
