import 'package:clockout_timer/data/concurrent_timer_repository.dart';
import 'package:clockout_timer/domain/concurrent_timer.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_clock.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<LocalConcurrentTimerRepository> repoWith(
    FakeClock clock,
    SharedPreferences prefs,
  ) async => LocalConcurrentTimerRepository(prefs, clock: clock);

  group('concurrent timers engine', () {
    test('add, rename, edit time, delete and validation', () {
      final clock = FakeClock();
      final engine = ConcurrentTimersEngine(clock: clock);

      engine.add('  First ');
      engine.add('Second');
      expect(engine.timers.map((t) => t.name), ['First', 'Second']);
      expect(engine.timers.every((t) => t.elapsedMs == 0), isTrue);
      expect(engine.timers.every((t) => t.isRunning == false), isTrue);
      expect(() => engine.add('   '), throwsArgumentError);

      final firstId = engine.timers.first.id;
      engine.update(firstId, name: 'Renamed', elapsedMs: 125000);
      expect(engine.timers.first.name, 'Renamed');
      expect(engine.timers.first.elapsedMs, 125000);
      expect(engine.timers.last.name, 'Second');
      expect(() => engine.update(firstId, name: ' '), throwsArgumentError);
      expect(() => engine.update(firstId, elapsedMs: -1), throwsArgumentError);

      engine.delete(firstId);
      expect(engine.timers.map((t) => t.name), ['Second']);
    });

    test('counts at 1x; start, pause, resume, reset are independent', () {
      final clock = FakeClock();
      final engine = ConcurrentTimersEngine(clock: clock);
      engine.add('A');
      engine.add('B');
      final a = engine.timers[0].id;
      final b = engine.timers[1].id;

      engine.start(a);
      clock.advance(const Duration(seconds: 10));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 10000);
      expect(computeConcurrentElapsedMs(engine.timers[1], clock.read()), 0);

      engine.start(b);
      clock.advance(const Duration(seconds: 5));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 15000);
      expect(computeConcurrentElapsedMs(engine.timers[1], clock.read()), 5000);

      engine.pause(a);
      clock.advance(const Duration(seconds: 10));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 15000);
      expect(computeConcurrentElapsedMs(engine.timers[1], clock.read()), 15000);

      engine.start(a);
      clock.advance(const Duration(seconds: 2));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 17000);
      expect(computeConcurrentElapsedMs(engine.timers[1], clock.read()), 17000);

      engine.reset(b);
      expect(engine.timers[1].elapsedMs, 0);
      expect(engine.timers[1].isRunning, isFalse);
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 17000);
      expect(engine.timers[0].isRunning, isTrue);

      engine.start(b);
      engine.reset(a);
      expect(engine.timers[0].elapsedMs, 0);
      expect(engine.timers[0].isRunning, isFalse);
      expect(engine.timers[1].isRunning, isTrue);
    });

    test('enabled timers start and stop with the main timer', () {
      final clock = FakeClock();
      final engine = ConcurrentTimersEngine(clock: clock);
      engine.add('A');
      engine.add('B');
      final a = engine.timers[0].id;
      final b = engine.timers[1].id;

      engine.setEnabled(a, true, mainRunning: false);
      engine.setEnabled(b, false, mainRunning: false);
      clock.advance(const Duration(seconds: 5));
      expect(engine.timers[0].isRunning, isFalse);
      expect(engine.timers[0].enabled, isTrue);
      expect(engine.timers[0].elapsedMs, 0);

      engine.syncWithMain(true);
      expect(engine.timers[0].isRunning, isTrue);
      expect(engine.timers[1].isRunning, isFalse);
      clock.advance(const Duration(seconds: 10));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 10000);
      expect(computeConcurrentElapsedMs(engine.timers[1], clock.read()), 0);

      engine.syncWithMain(false);
      expect(engine.timers[0].isRunning, isFalse);
      clock.advance(const Duration(seconds: 5));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 10000);

      engine.syncWithMain(true);
      clock.advance(const Duration(seconds: 3));
      expect(computeConcurrentElapsedMs(engine.timers[0], clock.read()), 13000);

      engine.setEnabled(a, false, mainRunning: true);
      expect(engine.timers[0].isRunning, isFalse);
      expect(engine.timers[0].elapsedMs, 13000);
      engine.syncWithMain(true);
      expect(engine.timers[0].isRunning, isFalse);

      engine.setEnabled(b, true, mainRunning: true);
      expect(engine.timers[1].isRunning, isTrue);
      engine.reset(b, mainRunning: true);
      expect(engine.timers[1].elapsedMs, 0);
      expect(engine.timers[1].isRunning, isTrue);
      expect(engine.timers[1].enabled, isTrue);
    });

    test(
      'runs alongside the main timer and ignores its mode and multiplier',
      () {
        final clock = FakeClock();
        final main = TimerEngine(clock: clock);
        final concurrent = ConcurrentTimersEngine(clock: clock);
        concurrent.add('Side');

        main.setMultiplier(4000000);
        main.setMode(TimerMode.countup);
        main.start();
        concurrent.start(concurrent.timers.first.id);
        clock.advance(const Duration(seconds: 10));
        expect(main.view().balanceMs, 40000);
        expect(
          computeConcurrentElapsedMs(concurrent.timers.first, clock.read()),
          10000,
        );

        main.pause();
        main.setMultiplier(500000);
        main.setMode(TimerMode.countdown);
        main.start();
        clock.advance(const Duration(seconds: 10));
        expect(main.view().balanceMs, 35000);
        expect(
          computeConcurrentElapsedMs(concurrent.timers.first, clock.read()),
          20000,
        );
      },
    );

    test('editing elapsed time settles first and keeps running state', () {
      final clock = FakeClock();
      final engine = ConcurrentTimersEngine(clock: clock);
      engine.add('A');
      final a = engine.timers.first.id;
      engine.start(a);
      clock.advance(const Duration(seconds: 10));
      engine.update(a, name: 'Edited', elapsedMs: 60000);
      expect(engine.timers.first.elapsedMs, 60000);
      expect(engine.timers.first.isRunning, isTrue);
      clock.advance(const Duration(seconds: 5));
      expect(
        computeConcurrentElapsedMs(engine.timers.first, clock.read()),
        65000,
      );

      engine.pause(a);
      engine.update(a, elapsedMs: 1000);
      expect(engine.timers.first.isRunning, isFalse);
      expect(engine.timers.first.elapsedMs, 1000);
    });

    test('defensive clock handling uses monotonic clock within one boot', () {
      final clock = FakeClock();
      final engine = ConcurrentTimersEngine(clock: clock);
      engine.add('A');
      final a = engine.timers.first.id;
      engine.start(a);
      clock.advance(const Duration(seconds: 10));
      clock.setWallClockDelta(const Duration(hours: 2).inMilliseconds);
      expect(engine.timers.first.elapsedMs, 0);
      expect(
        computeConcurrentElapsedMs(engine.timers.first, clock.read()),
        10000,
      );
      clock.setWallClockDelta(-const Duration(hours: 3).inMilliseconds);
      expect(
        computeConcurrentElapsedMs(engine.timers.first, clock.read()),
        10000,
      );
      // Monotonic time cannot go backwards; an implausible regression is
      // clamped to zero additional elapsed time.
      clock.monotonicMs -= 15000;
      expect(computeConcurrentElapsedMs(engine.timers.first, clock.read()), 0);
    });
  });

  group('concurrent timer persistence', () {
    test(
      'persists and restores after process termination using anchors',
      () async {
        final clock = FakeClock();
        final prefs = await SharedPreferences.getInstance();
        final repo = await repoWith(clock, prefs);
        var list = await repo.add('A');
        list = await repo.add('B');
        final a = list[0].id;
        final b = list[1].id;
        await repo.start(a);
        await repo.start(b);
        clock.advance(const Duration(minutes: 3));

        // Simulate process termination and relaunch.
        final relaunched = await repoWith(clock, prefs);
        final restored = await relaunched.load();
        expect(restored, hasLength(2));
        expect(
          computeConcurrentElapsedMs(restored[0], clock.read()),
          const Duration(minutes: 3).inMilliseconds,
        );
        expect(
          computeConcurrentElapsedMs(restored[1], clock.read()),
          const Duration(minutes: 3).inMilliseconds,
        );
        expect(restored[0].isRunning, isTrue);
        expect(restored[1].isRunning, isTrue);
        expect(restored[0].id, a);
        expect(restored[1].id, b);
        clock.advance(const Duration(minutes: 1));
        expect(
          computeConcurrentElapsedMs(restored[0], clock.read()),
          const Duration(minutes: 4).inMilliseconds,
        );

        await relaunched.pause(a);
        await relaunched.update(b, name: 'Bee', elapsedMs: 10000);
        final again = await repoWith(clock, prefs);
        final after = await again.load();
        expect(after[0].isRunning, isFalse);
        expect(
          computeConcurrentElapsedMs(after[0], clock.read()),
          const Duration(minutes: 4).inMilliseconds,
        );
        expect(after[1].name, 'Bee');
        expect(after[1].elapsedMs, 10000);
        expect(after[1].isRunning, isTrue);
      },
    );

    test('restores after device restart using wall-clock downtime', () async {
      final clock = FakeClock();
      final prefs = await SharedPreferences.getInstance();
      final repo = await repoWith(clock, prefs);
      final list = await repo.add('A');
      await repo.start(list.first.id);
      clock.advance(const Duration(minutes: 2));

      clock.reboot(downtime: const Duration(minutes: 3));
      final restored = await (await repoWith(clock, prefs)).load();
      expect(
        computeConcurrentElapsedMs(restored.first, clock.read()),
        const Duration(minutes: 5).inMilliseconds,
      );

      // After a reboot only the wall clock is available, so a backward
      // wall-clock jump is treated as zero elapsed time. This limitation is
      // documented in README.md.
      clock.setWallClockDelta(-const Duration(hours: 1).inMilliseconds);
      expect(computeConcurrentElapsedMs(restored.first, clock.read()), 0);
    });

    test(
      'reset and delete touch only the selected timer and not the main',
      () async {
        final clock = FakeClock();
        final prefs = await SharedPreferences.getInstance();
        final repo = await repoWith(clock, prefs);
        final main = TimerEngine(clock: clock);
        main.adjust(const Duration(minutes: 10).inMilliseconds);
        main.start();

        var list = await repo.add('A');
        list = await repo.add('B');
        final a = list[0].id;
        final b = list[1].id;
        await repo.start(a);
        await repo.start(b);
        clock.advance(const Duration(seconds: 20));

        await repo.reset(a);
        var current = await repo.load();
        expect(current[0].elapsedMs, 0);
        expect(computeConcurrentElapsedMs(current[1], clock.read()), 20000);
        expect(
          main.view().balanceMs,
          const Duration(minutes: 9, seconds: 40).inMilliseconds,
        );

        await repo.delete(a);
        current = await repo.load();
        expect(current.map((t) => t.id), [b]);
        expect(computeConcurrentElapsedMs(current.first, clock.read()), 20000);
        expect(
          main.view().balanceMs,
          const Duration(minutes: 9, seconds: 40).inMilliseconds,
        );
        expect(main.view().isRunning, isTrue);
      },
    );

    test('corrupt persisted data falls back to an empty list', () async {
      final clock = FakeClock();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(LocalConcurrentTimerRepository.storageKey, '{bad');
      final repo = await repoWith(clock, prefs);
      expect(await repo.load(), isEmpty);
    });
  });
}
