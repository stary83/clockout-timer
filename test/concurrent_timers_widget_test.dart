import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

Future<String> addTimer(
  WidgetTester tester,
  WidgetHarness harness,
  String name,
) async {
  await harness.tapFinder(
    tester,
    find.byKey(const ValueKey<String>('add-concurrent-timer')),
  );
  await tester.enterText(
    find.byKey(const ValueKey<String>('concurrent-name-field')),
    name,
  );
  await tester.tap(
    find.byKey(const ValueKey<String>('concurrent-save-button')),
  );
  await tester.pumpAndSettle();
  return harness.concurrentController.timers.last.id;
}

Finder inCard(String id, String text) => find.descendant(
  of: find.byKey(ValueKey<String>('concurrent-timer-$id')),
  matching: find.text(text),
);

void main() {
  testWidgets('toggles follow the main timer, edit and delete use icons', (
    tester,
  ) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    expect(
      find.text('No concurrent timers yet. Tap Add to create one.'),
      findsOneWidget,
    );
    final a = await addTimer(tester, harness, 'Timer A');
    final b = await addTimer(tester, harness, 'Timer B');
    expect(inCard(a, 'Timer A'), findsOneWidget);
    expect(inCard(b, 'Timer B'), findsOneWidget);
    expect(inCard(a, 'Inactive'), findsOneWidget);
    expect(inCard(a, '00:00:00'), findsOneWidget);
    expect(find.byKey(ValueKey<String>('concurrent-menu-$a')), findsNothing);
    expect(find.byKey(ValueKey<String>('concurrent-edit-$a')), findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('concurrent-delete-$a')),
      findsOneWidget,
    );

    // Turn on A while the main timer is paused: it stays inactive.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-toggle-$a')),
    );
    await harness.advance(tester, const Duration(seconds: 5));
    expect(inCard(a, 'Inactive'), findsOneWidget);
    expect(inCard(a, '00:00:00'), findsOneWidget);

    // Main timer with 2× multiplier running alongside two concurrent timers.
    await harness.tapText(tester, '+5 min');
    await harness.tapText(tester, '2×');
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-toggle-$b')),
    );
    expect(inCard(a, 'Active'), findsOneWidget);
    expect(inCard(b, 'Active'), findsOneWidget);

    await harness.advance(tester, const Duration(seconds: 30));
    expect(find.text('00:04:00'), findsOneWidget);
    expect(inCard(a, '00:00:30'), findsOneWidget);
    expect(inCard(b, '00:00:30'), findsOneWidget);

    // Pausing the main timer pauses both concurrent timers.
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(seconds: 10));
    expect(inCard(a, 'Inactive'), findsOneWidget);
    expect(inCard(b, 'Inactive'), findsOneWidget);
    expect(inCard(a, '00:00:30'), findsOneWidget);
    expect(inCard(b, '00:00:30'), findsOneWidget);

    // Starting the main timer starts them again.
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(seconds: 10));
    expect(inCard(a, 'Active'), findsOneWidget);
    expect(inCard(b, 'Active'), findsOneWidget);
    expect(inCard(a, '00:00:40'), findsOneWidget);
    expect(inCard(b, '00:00:40'), findsOneWidget);

    // Turning A off pauses only A.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-toggle-$a')),
    );
    await harness.advance(tester, const Duration(seconds: 10));
    expect(inCard(a, 'Inactive'), findsOneWidget);
    expect(inCard(a, '00:00:40'), findsOneWidget);
    expect(inCard(b, '00:00:50'), findsOneWidget);

    // Rename and edit time with the pencil icon.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-edit-$a')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit timer'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey<String>('concurrent-edit-name')),
      'Edited A',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('concurrent-edit-hours')),
      '0',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('concurrent-edit-minutes')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('concurrent-edit-seconds')),
      '5',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('concurrent-edit-save')),
    );
    await tester.pumpAndSettle();
    expect(inCard(a, 'Edited A'), findsOneWidget);
    expect(inCard(a, '00:01:05'), findsOneWidget);
    expect(inCard(a, 'Inactive'), findsOneWidget);
    expect(inCard(b, '00:00:50'), findsOneWidget);

    // Editing to zero is blocked; Reset is the explicit way to clear.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-edit-$b')),
    );
    await tester.pumpAndSettle();
    for (final key in <String>[
      'concurrent-edit-hours',
      'concurrent-edit-minutes',
      'concurrent-edit-seconds',
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), '0');
    }
    await tester.tap(
      find.byKey(const ValueKey<String>('concurrent-edit-save')),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Use Reset to clear accumulated time.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();

    // Reset B requires confirmation and does not touch A or the main timer.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-reset-$b')),
    );
    expect(find.text('Reset timer?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(inCard(b, '00:00:50'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-reset-$b')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('concurrent-confirm-reset')),
    );
    await tester.pumpAndSettle();
    expect(inCard(b, '00:00:00'), findsOneWidget);
    expect(inCard(b, 'Active'), findsOneWidget);
    expect(inCard(a, '00:01:05'), findsOneWidget);

    // Delete A with the trash icon requires confirmation.
    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-delete-$a')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete timer?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(inCard(a, 'Edited A'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(ValueKey<String>('concurrent-delete-$a')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('concurrent-confirm-delete')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey<String>('concurrent-timer-$a')), findsNothing);
    expect(inCard(b, 'Timer B'), findsOneWidget);

    // Resetting the main timer stops enabled concurrent timers without
    // resetting their elapsed time.
    await harness.advance(tester, const Duration(seconds: 5));
    expect(inCard(b, '00:00:05'), findsOneWidget);
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('reset-button')),
    );
    await harness.tapFinder(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Reset'),
      ),
    );
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(inCard(b, '00:00:05'), findsOneWidget);
    expect(inCard(b, 'Inactive'), findsOneWidget);
    await harness.advance(tester, const Duration(seconds: 5));
    expect(inCard(b, '00:00:05'), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);
  });

  testWidgets(
    'concurrent timers always run at 1× regardless of main settings',
    (tester) async {
      final clock = FakeClock();
      final harness = WidgetHarness(clock: clock);
      await harness.pump(tester);

      final a = await addTimer(tester, harness, 'Side');
      await harness.tapFinder(
        tester,
        find.byKey(ValueKey<String>('concurrent-toggle-$a')),
      );
      await harness.advance(tester, const Duration(seconds: 10));
      expect(inCard(a, '00:00:00'), findsOneWidget);

      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('mode-chip-countup')),
      );
      await harness.tapText(tester, '4×');
      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('start-pause-button')),
      );
      await harness.advance(tester, const Duration(seconds: 10));
      // Main count-up at 4×: 40 seconds. Concurrent timer: still 1× (10 s).
      expect(find.text('00:00:40'), findsOneWidget);
      expect(inCard(a, '00:00:10'), findsOneWidget);

      // Switching mode keeps the main timer running, so the concurrent
      // timer also keeps running. Main counts down 40 s at 4× to zero.
      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('mode-chip-countdown')),
      );
      await harness.advance(tester, const Duration(seconds: 10));
      expect(find.text('00:00:00'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(inCard(a, '00:00:20'), findsOneWidget);
      expect(inCard(a, 'Active'), findsOneWidget);
    },
  );
}
