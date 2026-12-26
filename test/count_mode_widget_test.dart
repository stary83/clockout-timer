import 'package:clockout_timer/domain/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

void main() {
  ChoiceChip chip(WidgetTester tester, String key) =>
      tester.widget<ChoiceChip>(find.byKey(ValueKey<String>(key)));

  testWidgets('mode switch uses highlight only, no dialog or snackbar', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    expect(chip(tester, 'mode-chip-countdown').selected, isTrue);
    expect(chip(tester, 'mode-chip-countup').selected, isFalse);
    final modeText = tester.widget<Text>(
      find.byKey(const ValueKey<String>('mode-label')),
    );
    expect(modeText.data, 'Countdown');

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('mode-chip-countup')),
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(chip(tester, 'mode-chip-countup').selected, isTrue);
    expect(chip(tester, 'mode-chip-countdown').selected, isFalse);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('mode-label')))
          .data,
      'Count-up',
    );
    expect(find.textContaining('Count-up adds time'), findsOneWidget);
  });

  testWidgets(
    'count-up increases at selected multiplier; switch keeps running',
    (tester) async {
      final clock = FakeClock();
      final harness = WidgetHarness(clock: clock);
      await harness.pump(tester);

      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('mode-chip-countup')),
      );
      await harness.tapText(tester, '2×');
      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('start-pause-button')),
      );
      await harness.advance(tester, const Duration(seconds: 30));
      expect(find.text('00:01:00'), findsOneWidget);
      expect(find.text('Rate 2×'), findsOneWidget);

      // Switching back preserves the value, keeps running and asks nothing.
      await harness.tapFinder(
        tester,
        find.byKey(const ValueKey<String>('mode-chip-countdown')),
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('00:01:00'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      await harness.advance(tester, const Duration(seconds: 15));
      expect(find.text('00:00:30'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
    },
  );

  testWidgets('switching countdown to count-up keeps value and running', (
    tester,
  ) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    await harness.tapText(tester, '+5 min');
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(minutes: 1));
    expect(find.text('00:04:00'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('mode-chip-countup')),
    );
    expect(find.text('00:04:00'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    await harness.advance(tester, const Duration(seconds: 30));
    expect(find.text('00:04:30'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
  });

  testWidgets('count-up mode never fires the zero-crossing alert', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('mode-chip-countup')),
    );
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(seconds: 10));
    expect(harness.notifier.alertCount, 0);
    expect(find.text('00:00:10'), findsOneWidget);

    // Subtracting through zero in count-up still does not alert.
    await harness.tapText(tester, '−15 min');
    expect(harness.notifier.alertCount, 0);
    expect(find.text('−00:14:50'), findsOneWidget);
  });

  testWidgets(
    'restored count-up snapshot increases and hides past-time label',
    (tester) async {
      final clock = FakeClock();
      final harness = WidgetHarness(
        clock: clock,
        snapshot: TimerSnapshot(
          balanceMs: -5000,
          anchorEpochMs: clock.epochMs,
          anchorMonotonicMs: clock.monotonicMs,
          bootId: clock.bootId,
          isRunning: true,
          multiplierMicros: 2000000,
          zeroAlertArmed: true,
          mode: TimerMode.countup,
        ),
      );
      await harness.pump(tester);

      expect(find.text('−00:00:05'), findsOneWidget);
      expect(find.text('Past clock-out time'), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey<String>('mode-label')))
            .data,
        'Count-up',
      );
      await harness.advance(tester, const Duration(seconds: 1));
      expect(find.text('−00:00:03'), findsOneWidget);
      expect(harness.notifier.alertCount, 0);
    },
  );

  testWidgets('reset keeps the selected mode and multiplier', (tester) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('mode-chip-countup')),
    );
    await harness.tapText(tester, '2×');
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(seconds: 10));
    expect(find.text('00:00:20'), findsOneWidget);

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
    expect(chip(tester, 'mode-chip-countup').selected, isTrue);
    expect(find.text('Rate 2×'), findsOneWidget);
  });
}
