import 'dart:convert';

import 'package:clockout_timer/data/local_timer_repository.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_clock.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('persists and restores balance, running state and multiplier', () async {
    final clock = FakeClock();
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalTimerRepository(prefs: prefs, clock: clock);

    await repo.adjust(const Duration(minutes: 20).inMilliseconds);
    await repo.setMultiplier(2000000);
    await repo.start();
    clock.advance(const Duration(minutes: 3));

    // Simulate process termination and relaunch.
    final restored = LocalTimerRepository(prefs: prefs, clock: clock);
    final view = await restored.load();
    expect(view.balanceMs, const Duration(minutes: 14).inMilliseconds);
    expect(view.isRunning, isTrue);
    expect(view.multiplierMicros, 2000000);
    expect(view.snapshot.anchorEpochMs, clock.epochMs - 180000);
  });

  test('persists pause and reset', () async {
    final clock = FakeClock();
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalTimerRepository(prefs: prefs, clock: clock);

    await repo.adjust(const Duration(minutes: 5).inMilliseconds);
    await repo.start();
    clock.advance(const Duration(minutes: 1));
    await repo.pause();

    final afterPause = await LocalTimerRepository(
      prefs: prefs,
      clock: clock,
    ).load();
    expect(afterPause.balanceMs, const Duration(minutes: 4).inMilliseconds);
    expect(afterPause.isRunning, isFalse);

    clock.advance(const Duration(hours: 1));
    expect(
      (await LocalTimerRepository(prefs: prefs, clock: clock).load()).balanceMs,
      const Duration(minutes: 4).inMilliseconds,
    );

    await repo.reset();
    final afterReset = await LocalTimerRepository(
      prefs: prefs,
      clock: clock,
    ).load();
    expect(afterReset.balanceMs, 0);
    expect(afterReset.isRunning, isFalse);
    expect(afterReset.snapshot.zeroAlertArmed, isTrue);
  });

  test('restores across device reboot using wall clock downtime', () async {
    final clock = FakeClock();
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalTimerRepository(prefs: prefs, clock: clock);

    await repo.adjust(const Duration(minutes: 10).inMilliseconds);
    await repo.start();
    clock.advance(const Duration(minutes: 2));

    clock.reboot(downtime: const Duration(minutes: 3));
    final restored = await LocalTimerRepository(
      prefs: prefs,
      clock: clock,
    ).load();
    expect(restored.balanceMs, const Duration(minutes: 5).inMilliseconds);
    expect(restored.isRunning, isTrue);
  });

  test(
    'zero-crossing alert flag is persisted when crossing in background',
    () async {
      final clock = FakeClock();
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalTimerRepository(prefs: prefs, clock: clock);

      await repo.adjust(const Duration(seconds: 10).inMilliseconds);
      await repo.start();
      clock.advance(const Duration(seconds: 15));

      final result = await repo.refresh();
      expect(result.zeroCrossingAlert, isTrue);
      expect(result.balanceMs, -5000);

      final raw = prefs.getString(LocalTimerRepository.storageKey)!;
      final persisted = TimerSnapshot.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      expect(persisted.zeroAlertArmed, isFalse);

      // Relaunch and advance: no repeated alert.
      final relaunched = LocalTimerRepository(prefs: prefs, clock: clock);
      clock.advance(const Duration(seconds: 30));
      expect((await relaunched.refresh()).zeroCrossingAlert, isFalse);
    },
  );
}
