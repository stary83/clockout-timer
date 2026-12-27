import 'package:clockout_timer/domain/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

void main() {
  testWidgets('main screen shows start control and zero balance', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Rate 1×'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('reset-button')), findsOneWidget);
  });

  testWidgets('start, pause and reset with confirmation', (tester) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    await harness.tapText(tester, '+5 min');
    expect(find.text('00:05:00'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    expect(find.text('Pause'), findsOneWidget);

    await harness.advance(tester, const Duration(minutes: 1));
    expect(find.text('00:04:00'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    expect(find.text('Start'), findsOneWidget);

    // Reset asks for confirmation and cancels cleanly.
    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('reset-button')),
    );
    expect(find.text('Reset timer?'), findsOneWidget);
    await harness.tapText(tester, 'Cancel');
    await tester.pumpAndSettle();
    expect(find.text('00:04:00'), findsOneWidget);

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
    await tester.pumpAndSettle();
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('adds and subtracts time including custom duration', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    await harness.tapText(tester, '−15 min');
    expect(find.text('−00:15:00'), findsOneWidget);
    expect(find.text('Past clock-out time'), findsOneWidget);

    await harness.tapText(tester, '+15 min');
    expect(find.text('00:00:00'), findsOneWidget);
    await harness.tapText(tester, '+5 min');
    expect(find.text('00:05:00'), findsOneWidget);

    await harness.tapText(tester, 'Custom subtract');
    await tester.enterText(find.byType(TextField).at(0), '0');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.enterText(find.byType(TextField).at(2), '30');
    await harness.tapText(tester, 'Apply');
    expect(find.text('00:02:30'), findsOneWidget);
  });

  testWidgets('negative time displays with minus sign and keeps counting', (
    tester,
  ) async {
    final harness = WidgetHarness(
      clock: FakeClock(),
      snapshot: TimerSnapshot(
        balanceMs: -(12 * 60 + 34) * 1000,
        anchorEpochMs: 1000000000000,
        anchorMonotonicMs: 0,
        bootId: 'boot-1',
        isRunning: true,
        multiplierMicros: 2000000,
        zeroAlertArmed: false,
      ),
    );
    await harness.pump(tester);

    expect(find.text('−00:12:34'), findsOneWidget);
    expect(find.text('Past clock-out time'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Rate 2×'), findsOneWidget);
    expect(
      find.textContaining('2 balance-seconds per real second'),
      findsOneWidget,
    );
    await harness.advance(tester, const Duration(seconds: 1));
    expect(find.text('−00:12:36'), findsOneWidget);
  });

  testWidgets('multiplier presets and explanation update', (tester) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    expect(
      find.textContaining('1 balance-second per real second'),
      findsOneWidget,
    );
    await harness.tapText(tester, '0.5×');
    expect(find.text('Rate 0.5×'), findsOneWidget);
    expect(
      find.textContaining('1 balance-second per 2 real seconds'),
      findsOneWidget,
    );
    await harness.tapText(tester, 'Custom');
    await tester.enterText(find.byType(TextField), '1.25');
    await harness.tapText(tester, 'Apply');
    expect(find.text('Rate 1.25×'), findsOneWidget);
  });

  testWidgets('zero-crossing alert fires once while continuing below zero', (
    tester,
  ) async {
    final clock = FakeClock();
    final harness = WidgetHarness(clock: clock);
    await harness.pump(tester);

    await harness.tapText(tester, 'Custom add');
    await tester.enterText(find.byType(TextField).at(0), '0');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.enterText(find.byType(TextField).at(2), '10');
    await harness.tapText(tester, 'Apply');
    expect(find.text('00:00:10'), findsOneWidget);

    await harness.tapFinder(
      tester,
      find.byKey(const ValueKey<String>('start-pause-button')),
    );
    await harness.advance(tester, const Duration(seconds: 12));
    expect(harness.notifier.alertCount, 1);
    expect(find.text('−00:00:02'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    await harness.advance(tester, const Duration(seconds: 10));
    expect(harness.notifier.alertCount, 1);
    expect(find.text('−00:00:12'), findsOneWidget);
  });

  testWidgets('settings sheet controls alert sound and vibration', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
    expect(find.text('Appearance'), findsOneWidget);
    final soundSwitch = find.byType(Switch).first;
    expect(tester.widget<Switch>(soundSwitch).value, isTrue);
    await tester.ensureVisible(soundSwitch);
    await tester.pumpAndSettle();
    await tester.tap(soundSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    expect(harness.controller.view!.snapshot.alertSoundEnabled, isFalse);
  });

  testWidgets('custom multiplier invalid input shows validation message', (
    tester,
  ) async {
    final harness = WidgetHarness(clock: FakeClock());
    await harness.pump(tester);

    await harness.tapText(tester, 'Custom');
    await tester.enterText(find.byType(TextField), '25');
    await harness.tapText(tester, 'Apply');
    expect(
      find.textContaining('Enter a number from 0.1 to 10'),
      findsOneWidget,
    );
  });
}
