import 'package:clockout_timer/data/in_memory_timer_repository.dart';
import 'package:clockout_timer/data/preset.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:clockout_timer/notifications/alert_notifier.dart';
import 'package:clockout_timer/state/timer_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_clock.dart';

void main() {
  TimerEngine engine(FakeClock clock) => TimerEngine(clock: clock);

  group('count-up mode', () {
    test('counts up from zero; start, pause, resume and reset work', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.setMode(TimerMode.countup);
      expect(timer.view().mode, TimerMode.countup);

      timer.start();
      clock.advance(const Duration(seconds: 65));
      expect(timer.view().balanceMs, 65000);
      expect(timer.view().formattedBalance, '00:01:05');

      timer.pause();
      clock.advance(const Duration(hours: 1));
      expect(timer.view().balanceMs, 65000);
      expect(timer.view().isRunning, isFalse);

      timer.start();
      clock.advance(const Duration(seconds: 10));
      expect(timer.view().balanceMs, 75000);

      timer.reset();
      final view = timer.view();
      expect(view.balanceMs, 0);
      expect(view.isRunning, isFalse);
      expect(view.mode, TimerMode.countup);
      clock.advance(const Duration(minutes: 5));
      expect(timer.view().balanceMs, 0);
    });

    test('applies 0.5x, 1x, 2x and 4x in both modes', () {
      const cases = <(int, Duration, int)>[
        (500000, Duration(seconds: 4), 2000),
        (1000000, Duration(seconds: 4), 4000),
        (2000000, Duration(seconds: 4), 8000),
        (4000000, Duration(seconds: 4), 16000),
      ];
      for (final (micros, real, delta) in cases) {
        final clock = FakeClock();
        final countdown = engine(clock);
        countdown.adjust(100000);
        countdown.setMultiplier(micros);
        countdown.start();
        clock.advance(real);
        expect(
          countdown.view().balanceMs,
          100000 - delta,
          reason: 'countdown at $micros',
        );

        final upClock = FakeClock();
        final countup = engine(upClock);
        countup.setMode(TimerMode.countup);
        countup.setMultiplier(micros);
        countup.start();
        upClock.advance(real);
        expect(countup.view().balanceMs, delta, reason: 'countup at $micros');
      }
    });

    test('counts up from a preserved nonzero value after switching mode', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(const Duration(minutes: 5).inMilliseconds);
      timer.start();
      clock.advance(const Duration(minutes: 1));
      expect(timer.view().balanceMs, const Duration(minutes: 4).inMilliseconds);

      timer.setMode(TimerMode.countup);
      expect(timer.view().balanceMs, const Duration(minutes: 4).inMilliseconds);
      expect(timer.view().isRunning, isTrue);
      clock.advance(const Duration(seconds: 30));
      expect(
        timer.view().balanceMs,
        const Duration(minutes: 4, seconds: 30).inMilliseconds,
      );

      timer.setMultiplier(2000000);
      clock.advance(const Duration(seconds: 15));
      expect(timer.view().balanceMs, const Duration(minutes: 5).inMilliseconds);
    });

    test('changing multiplier mid-run settles old rate first in count-up', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.setMode(TimerMode.countup);
      timer.start();
      clock.advance(const Duration(minutes: 1));
      expect(timer.view().balanceMs, 60000);

      timer.setMultiplier(4000000);
      expect(timer.view().balanceMs, 60000);
      clock.advance(const Duration(seconds: 30));
      expect(timer.view().balanceMs, 60000 + 120000);

      timer.setMultiplier(500000);
      expect(timer.view().balanceMs, 180000);
      clock.advance(const Duration(seconds: 4));
      expect(timer.view().balanceMs, 182000);
    });

    test('switching mode settles with old mode and keeps running', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.setMultiplier(2000000);
      timer.adjust(10000);
      timer.start();
      clock.advance(const Duration(seconds: 3));
      expect(timer.view().balanceMs, 4000);

      timer.setMode(TimerMode.countup);
      final switched = timer.view();
      expect(switched.balanceMs, 4000);
      expect(switched.isRunning, isTrue);
      expect(switched.mode, TimerMode.countup);
      clock.advance(const Duration(seconds: 3));
      expect(timer.view().balanceMs, 10000);

      timer.setMode(TimerMode.countdown);
      final back = timer.view();
      expect(back.balanceMs, 10000);
      expect(back.isRunning, isTrue);
      expect(back.mode, TimerMode.countdown);
      expect(back.snapshot.zeroAlertArmed, isTrue);
      clock.advance(const Duration(seconds: 5));
      expect(timer.refresh().zeroCrossingAlert, isTrue);
    });

    test('selecting the current mode keeps the timer running', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(const Duration(minutes: 5).inMilliseconds);
      timer.start();
      clock.advance(const Duration(minutes: 1));
      timer.setMode(TimerMode.countdown);
      expect(timer.view().isRunning, isTrue);
      expect(timer.view().balanceMs, const Duration(minutes: 4).inMilliseconds);
    });

    test('add and subtract while running and paused in count-up', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.setMode(TimerMode.countup);
      timer.start();
      clock.advance(const Duration(seconds: 10));
      timer.adjust(const Duration(minutes: 5).inMilliseconds);
      expect(timer.view().balanceMs, 310000);
      timer.adjust(-15000);
      expect(timer.view().balanceMs, 295000);
      timer.pause();
      timer.adjust(1000);
      expect(timer.view().balanceMs, 296000);
      clock.advance(const Duration(minutes: 1));
      expect(timer.view().balanceMs, 296000);
    });

    test('count-up never triggers the countdown zero alert', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(-10000);
      timer.setMode(TimerMode.countup);
      timer.start();
      clock.advance(const Duration(seconds: 15));
      expect(timer.view().balanceMs, 5000);
      expect(timer.refresh().zeroCrossingAlert, isFalse);

      final manual = timer.adjust(-60000);
      expect(manual.balanceMs, -55000);
      expect(manual.zeroCrossingAlert, isFalse);
      clock.advance(const Duration(seconds: 5));
      expect(timer.refresh().zeroCrossingAlert, isFalse);
    });

    test('countdown alert still fires once and continues negative', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(10000);
      timer.start();
      clock.advance(const Duration(seconds: 10));
      expect(timer.refresh().zeroCrossingAlert, isTrue);
      clock.advance(const Duration(seconds: 30));
      final later = timer.refresh();
      expect(later.zeroCrossingAlert, isFalse);
      expect(later.balanceMs, -30000);
      expect(later.isRunning, isTrue);
    });

    test('persists mode, value, running state and multiplier', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.setMode(TimerMode.countup);
      timer.setMultiplier(2000000);
      timer.adjust(60000);
      timer.start();
      clock.advance(const Duration(seconds: 10));
      final json = timer.snapshot.toJson();

      final restored = TimerEngine(
        clock: clock,
        snapshot: TimerSnapshot.fromJson(json),
      );
      expect(restored.view().mode, TimerMode.countup);
      expect(restored.view().multiplierMicros, 2000000);
      expect(restored.view().isRunning, isTrue);
      expect(restored.view().balanceMs, 80000);
      clock.advance(const Duration(seconds: 5));
      expect(restored.view().balanceMs, 90000);
    });
  });

  group('preset application', () {
    late FakeClock clock;
    late TimerController controller;

    setUp(() async {
      clock = FakeClock();
      controller = TimerController(
        repository: InMemoryTimerRepository(clock: clock),
        alertNotifier: const NoopAlertNotifier(),
      );
      await controller.initialize();
      addTearDown(controller.dispose);
    });

    Preset preset({
      required int durationMs,
      PresetAction action = PresetAction.add,
      int multiplierMicros = 1000000,
    }) => Preset(
      id: 'p',
      name: 'p',
      durationMs: durationMs,
      multiplierMicros: multiplierMicros,
      action: action,
    );

    test('add preset works while paused and while running', () async {
      await controller.adjust(5 * 60000);
      await controller.applyPreset(preset(durationMs: 15 * 60000));
      expect(controller.balanceMs, 20 * 60000);

      await controller.start();
      clock.advance(const Duration(minutes: 1));
      await controller.refresh();
      expect(controller.balanceMs, 19 * 60000);

      await controller.applyPreset(preset(durationMs: 15 * 60000));
      expect(controller.balanceMs, 34 * 60000);
      expect(controller.isRunning, isTrue);
      clock.advance(const Duration(minutes: 1));
      await controller.refresh();
      expect(controller.balanceMs, 33 * 60000);
    });

    test(
      'set preset works while paused and running, including negative',
      () async {
        await controller.applyPreset(
          preset(durationMs: 30 * 60000, action: PresetAction.set),
        );
        expect(controller.balanceMs, 30 * 60000);

        await controller.start();
        clock.advance(const Duration(minutes: 1));
        await controller.applyPreset(
          preset(durationMs: 10 * 60000, action: PresetAction.set),
        );
        expect(controller.balanceMs, 10 * 60000);
        expect(controller.isRunning, isTrue);

        await controller.pause();
        await controller.applyPreset(
          preset(durationMs: -5 * 60000, action: PresetAction.set),
        );
        expect(controller.balanceMs, -5 * 60000);
        expect(controller.isRunning, isFalse);
      },
    );

    test('negative add preset subtracts from the current value', () async {
      await controller.adjust(20 * 60000);
      await controller.applyPreset(preset(durationMs: -10 * 60000));
      expect(controller.balanceMs, 10 * 60000);
      await controller.applyPreset(preset(durationMs: -30 * 60000));
      expect(controller.balanceMs, -20 * 60000);
    });

    test('preset with a different multiplier settles old rate first', () async {
      await controller.adjust(10 * 60000);
      await controller.start();
      clock.advance(const Duration(minutes: 1));
      await controller.refresh();
      expect(controller.balanceMs, 9 * 60000);

      await controller.applyPreset(
        preset(durationMs: 60000, multiplierMicros: 2000000),
      );
      expect(controller.multiplierMicros, 2000000);
      expect(controller.balanceMs, 10 * 60000);
      clock.advance(const Duration(seconds: 30));
      await controller.refresh();
      expect(controller.balanceMs, 9 * 60000);
    });

    test(
      'preset actions work in count-up mode without changing the mode',
      () async {
        await controller.setMode(TimerMode.countup);
        await controller.start();
        clock.advance(const Duration(seconds: 10));
        await controller.refresh();
        expect(controller.balanceMs, 10000);

        await controller.applyPreset(preset(durationMs: 5 * 60000));
        expect(controller.balanceMs, 310000);
        await controller.applyPreset(
          preset(durationMs: 2 * 60000, action: PresetAction.set),
        );
        expect(controller.balanceMs, 120000);
        expect(controller.mode, TimerMode.countup);
        expect(controller.isRunning, isTrue);
      },
    );
  });
}
