import 'package:clockout_timer/domain/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_clock.dart';

void main() {
  const oneMinute = Duration(minutes: 1);
  const fiveMinutes = Duration(minutes: 5);
  const tenMinutes = Duration(minutes: 10);
  const fifteenMinutes = Duration(minutes: 15);

  TimerEngine engine(FakeClock clock, {TimerSnapshot? snapshot}) =>
      TimerEngine(clock: clock, snapshot: snapshot);

  group('start, pause, resume, reset', () {
    test('paused timer does not change balance as time passes', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);

      clock.advance(const Duration(hours: 2));
      expect(timer.view().balanceMs, fiveMinutes.inMilliseconds);
      expect(timer.view().isRunning, isFalse);
    });

    test('start counts down, pause freezes, resume continues', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);

      timer.start();
      clock.advance(oneMinute);
      expect(timer.view().balanceMs, Duration(minutes: 4).inMilliseconds);

      timer.pause();
      clock.advance(const Duration(hours: 1));
      expect(timer.view().balanceMs, Duration(minutes: 4).inMilliseconds);

      timer.start();
      clock.advance(oneMinute);
      expect(timer.view().balanceMs, Duration(minutes: 3).inMilliseconds);
    });

    test(
      'starting an already running timer does not re-anchor or lose time',
      () {
        final clock = FakeClock();
        final timer = engine(clock);
        timer.adjust(tenMinutes.inMilliseconds);
        timer.start();
        clock.advance(oneMinute);
        timer.start();
        expect(timer.view().balanceMs, Duration(minutes: 9).inMilliseconds);
      },
    );

    test('reset sets balance to zero, pauses, and re-arms alert', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);
      timer.start();
      clock.advance(oneMinute);
      timer.pause();
      timer.reset();

      final view = timer.view();
      expect(view.balanceMs, 0);
      expect(view.isRunning, isFalse);
      expect(view.snapshot.zeroAlertArmed, isTrue);
      clock.advance(const Duration(hours: 1));
      expect(timer.view().balanceMs, 0);
    });
  });

  group('adding and subtracting while paused or running', () {
    test('add and subtract while paused', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);
      expect(timer.view().balanceMs, fiveMinutes.inMilliseconds);
      timer.adjust(-twoMinutesMs());
      expect(timer.view().balanceMs, Duration(minutes: 3).inMilliseconds);
    });

    test('add and subtract while running settle elapsed time first', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);
      timer.setMultiplier(2000000); // 2x
      timer.start();

      clock.advance(const Duration(minutes: 1)); // 2 balance-minutes used
      timer.adjust(fiveMinutes.inMilliseconds); // 3 + 5 = 8 balance-minutes
      expect(timer.view().balanceMs, Duration(minutes: 8).inMilliseconds);

      clock.advance(const Duration(minutes: 1)); // 2 more used -> 6
      timer.adjust(-twoMinutesMs()); // -> 4
      expect(timer.view().balanceMs, Duration(minutes: 4).inMilliseconds);
    });

    test('adding 15 minutes to -10 minutes results in +5 minutes', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(-tenMinutes.inMilliseconds);
      expect(timer.view().formattedBalance, '−00:10:00');
      timer.adjust(fifteenMinutes.inMilliseconds);
      expect(timer.view().formattedBalance, '00:05:00');
      expect(timer.view().balanceMs, fiveMinutes.inMilliseconds);
    });
  });

  group('multipliers 0.5x, 1x, 2x, 4x', () {
    for (final entry in <MapEntry<String, Object>>[
      MapEntry('0.5x', MapEntry(500000, Duration(minutes: 10))),
      MapEntry('1x', MapEntry(1000000, Duration(minutes: 5))),
      MapEntry('2x', MapEntry(2000000, Duration(minutes: 2, seconds: 30))),
      MapEntry('4x', MapEntry(4000000, Duration(minutes: 1, seconds: 15))),
    ]) {
      test('$entry consumes 5 balance-minutes in the expected real time', () {
        final clock = FakeClock();
        final spec = entry.value as MapEntry<int, Duration>;
        final timer = engine(clock);
        timer.adjust(fiveMinutes.inMilliseconds);
        timer.setMultiplier(spec.key);
        timer.start();
        clock.advance(spec.value);
        expect(timer.view().balanceMs, 0);
      });
    }

    test('custom multiplier validation rejects invalid values', () {
      final timer = engine(FakeClock());
      expect(() => timer.setMultiplier(0), throwsArgumentError);
      expect(() => timer.setMultiplier(-1000000), throwsArgumentError);
      expect(() => timer.setMultiplier(99999), throwsArgumentError);
      expect(() => timer.setMultiplier(10000001), throwsArgumentError);
      expect(() => timer.setMultiplier(1250000), returnsNormally);
    });

    test(
      'changing multiplier mid-run settles elapsed time with the old rate',
      () {
        final clock = FakeClock();
        final timer = engine(clock);
        timer.adjust(fiveMinutes.inMilliseconds);
        timer.setMultiplier(1000000); // 1x
        timer.start();

        clock.advance(oneMinute); // 1 balance-minute at 1x -> 4 left
        timer.setMultiplier(4000000); // 4x from now only
        expect(timer.view().balanceMs, Duration(minutes: 4).inMilliseconds);

        clock.advance(oneMinute); // 4 balance-minutes at 4x -> 0
        expect(timer.view().balanceMs, 0);
        clock.advance(const Duration(seconds: 1));
        expect(timer.view().balanceMs, -4000);

        // Switching back to 0.5x does not restore any time.
        timer.setMultiplier(500000);
        expect(timer.view().balanceMs, -4000);
        clock.advance(const Duration(seconds: 2));
        expect(timer.view().balanceMs, -5000);
      },
    );
  });

  group('zero crossing and continued negative counting', () {
    test('counts through zero into negative time without stopping', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(Duration(seconds: 10).inMilliseconds);
      timer.start();

      clock.advance(const Duration(seconds: 10));
      final atZero = timer.refresh();
      expect(atZero.balanceMs, 0);
      expect(atZero.isRunning, isTrue);
      expect(atZero.zeroCrossingAlert, isTrue);

      clock.advance(const Duration(seconds: 12));
      final negative = timer.refresh();
      expect(negative.balanceMs, -12000);
      expect(negative.formattedBalance, '−00:00:12');
      expect(negative.zeroCrossingAlert, isFalse);
      expect(negative.isRunning, isTrue);
    });

    test('alert fires once per positive-to-negative cycle', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(Duration(seconds: 10).inMilliseconds);
      timer.start();

      clock.advance(const Duration(seconds: 11));
      expect(timer.refresh().zeroCrossingAlert, isTrue);
      for (var i = 0; i < 20; i++) {
        clock.advance(const Duration(seconds: 1));
        expect(timer.refresh().zeroCrossingAlert, isFalse);
      }

      // Adding time to go positive re-arms for a future crossing.
      timer.adjust(Duration(seconds: 30).inMilliseconds);
      expect(timer.snapshot.zeroAlertArmed, isTrue);
      clock.advance(const Duration(seconds: 31));
      expect(timer.refresh().zeroCrossingAlert, isTrue);
      clock.advance(const Duration(seconds: 5));
      expect(timer.refresh().zeroCrossingAlert, isFalse);
    });

    test('negative balance grows according to selected multiplier', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(-tenMinutes.inMilliseconds);
      timer.setMultiplier(2000000); // 2x
      timer.start();
      clock.advance(oneMinute);
      expect(timer.view().balanceMs, -Duration(minutes: 12).inMilliseconds);
      expect(timer.view().formattedBalance, '−00:12:00');
      expect(timer.refresh().zeroCrossingAlert, isFalse);
    });

    test('adding and subtracting while negative', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(-tenMinutes.inMilliseconds);
      timer.adjust(fiveMinutes.inMilliseconds);
      expect(timer.view().formattedBalance, '−00:05:00');
      timer.adjust(-fiveMinutes.inMilliseconds);
      expect(timer.view().formattedBalance, '−00:10:00');
      timer.adjust(fifteenMinutes.inMilliseconds);
      expect(timer.view().formattedBalance, '00:05:00');
    });

    test('manual subtraction crossing zero while running alerts once', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(Duration(seconds: 30).inMilliseconds);
      timer.start();
      final result = timer.adjust(-fifteenMinutes.inMilliseconds);
      expect(result.zeroCrossingAlert, isTrue);
      expect(
        result.balanceMs,
        -Duration(minutes: 14, seconds: 30).inMilliseconds,
      );
      expect(timer.refresh().zeroCrossingAlert, isFalse);
    });
  });

  group('persistence, restoration and defensive clock handling', () {
    test('restores balance after app relaunch / process termination', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(Duration(minutes: 20).inMilliseconds);
      timer.setMultiplier(2000000);
      timer.start();
      clock.advance(const Duration(minutes: 3)); // 6 balance-minutes used

      final json = timer.snapshot.toJson();
      // Simulate process death: new engine from the same persisted JSON.
      final restored = engine(clock, snapshot: TimerSnapshot.fromJson(json));
      expect(restored.view().balanceMs, Duration(minutes: 14).inMilliseconds);
      expect(restored.view().isRunning, isTrue);
      expect(restored.view().multiplierMicros, 2000000);
    });

    test('restores after device restart using wall clock downtime', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(Duration(minutes: 10).inMilliseconds);
      timer.setMultiplier(1000000);
      timer.start();
      clock.advance(const Duration(minutes: 2));

      final persisted = TimerSnapshot.fromJson(timer.snapshot.toJson());
      clock.reboot(downtime: const Duration(minutes: 3));
      final restored = engine(clock, snapshot: persisted);
      expect(restored.view().balanceMs, Duration(minutes: 5).inMilliseconds);
      expect(restored.view().isRunning, isTrue);
    });

    test(
      'ignores backward wall-clock jumps while monotonic clock is available',
      () {
        final clock = FakeClock();
        final timer = engine(clock);
        timer.adjust(fiveMinutes.inMilliseconds);
        timer.start();
        clock.advance(oneMinute);
        clock.setWallClockDelta(-const Duration(hours: 2).inMilliseconds);
        expect(timer.view().balanceMs, Duration(minutes: 4).inMilliseconds);
      },
    );

    test(
      'ignores forward wall-clock jumps while monotonic clock is available',
      () {
        final clock = FakeClock();
        final timer = engine(clock);
        timer.adjust(fiveMinutes.inMilliseconds);
        timer.start();
        clock.setWallClockDelta(const Duration(hours: 2).inMilliseconds);
        expect(timer.view().balanceMs, fiveMinutes.inMilliseconds);
      },
    );

    test('negative monotonic delta is clamped to zero', () {
      final clock = FakeClock();
      final timer = engine(clock);
      timer.adjust(fiveMinutes.inMilliseconds);
      timer.start();
      clock.monotonicMs -= 5000;
      expect(timer.view().balanceMs, fiveMinutes.inMilliseconds);
    });
  });
}

int twoMinutesMs() => const Duration(minutes: 2).inMilliseconds;
