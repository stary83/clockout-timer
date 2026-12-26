import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/clock.dart';
import '../domain/concurrent_timer.dart';

/// Persistence boundary for user-created concurrent timers.
abstract class ConcurrentTimerRepository {
  Future<List<ConcurrentTimer>> load();
  Future<List<ConcurrentTimer>> add(String name);
  Future<List<ConcurrentTimer>> update(
    String id, {
    String? name,
    int? elapsedMs,
  });
  Future<List<ConcurrentTimer>> start(String id);
  Future<List<ConcurrentTimer>> pause(String id);
  Future<List<ConcurrentTimer>> reset(String id, {bool mainRunning = false});
  Future<List<ConcurrentTimer>> setEnabled(
    String id,
    bool enabled, {
    required bool mainRunning,
  });
  Future<List<ConcurrentTimer>> syncWithMain(bool mainRunning);
  Future<List<ConcurrentTimer>> reload();
  Future<List<ConcurrentTimer>> delete(String id);
  Future<void> dispose();
}

/// Local-only repository backed by SharedPreferences. Stores identifiers,
/// names, accumulated durations, active state and timing anchors for each
/// concurrent timer.
class LocalConcurrentTimerRepository implements ConcurrentTimerRepository {
  LocalConcurrentTimerRepository(this._prefs, {TimerClock? clock})
    : _clock = clock ?? const SystemTimerClock();

  static const String storageKey = 'clockout_timer.concurrent.v1';

  final SharedPreferences _prefs;
  final TimerClock _clock;
  ConcurrentTimersEngine? _engine;

  List<ConcurrentTimer> _readPersisted() {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return const <ConcurrentTimer>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => ConcurrentTimer.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const <ConcurrentTimer>[];
    }
  }

  ConcurrentTimersEngine _ensureEngine() => _engine ??= ConcurrentTimersEngine(
    clock: _clock,
    timers: _readPersisted(),
  );

  Future<List<ConcurrentTimer>> _apply(
    List<ConcurrentTimer> Function() action,
  ) async {
    final next = action();
    await _prefs.setString(
      storageKey,
      jsonEncode(next.map((timer) => timer.toJson()).toList()),
    );
    return next;
  }

  @override
  Future<List<ConcurrentTimer>> load() async =>
      List<ConcurrentTimer>.unmodifiable(_ensureEngine().timers);

  @override
  Future<List<ConcurrentTimer>> add(String name) =>
      _apply(() => _ensureEngine().add(name));

  @override
  Future<List<ConcurrentTimer>> update(
    String id, {
    String? name,
    int? elapsedMs,
  }) => _apply(
    () => _ensureEngine().update(id, name: name, elapsedMs: elapsedMs),
  );

  @override
  Future<List<ConcurrentTimer>> start(String id) =>
      _apply(() => _ensureEngine().start(id));

  @override
  Future<List<ConcurrentTimer>> pause(String id) =>
      _apply(() => _ensureEngine().pause(id));

  @override
  Future<List<ConcurrentTimer>> reset(String id, {bool mainRunning = false}) =>
      _apply(() => _ensureEngine().reset(id, mainRunning: mainRunning));

  @override
  Future<List<ConcurrentTimer>> setEnabled(
    String id,
    bool enabled, {
    required bool mainRunning,
  }) => _apply(
    () => _ensureEngine().setEnabled(id, enabled, mainRunning: mainRunning),
  );

  @override
  Future<List<ConcurrentTimer>> syncWithMain(bool mainRunning) =>
      _apply(() => _ensureEngine().syncWithMain(mainRunning));

  @override
  Future<List<ConcurrentTimer>> reload() async {
    await _prefs.reload();
    _engine = ConcurrentTimersEngine(clock: _clock, timers: _readPersisted());
    return List<ConcurrentTimer>.unmodifiable(_engine!.timers);
  }

  @override
  Future<List<ConcurrentTimer>> delete(String id) =>
      _apply(() => _ensureEngine().delete(id));

  @override
  Future<void> dispose() async {}
}

/// In-memory repository for widget tests. Uses the same pure engine and
/// anchor-based math as the persisted implementation.
class InMemoryConcurrentTimerRepository implements ConcurrentTimerRepository {
  InMemoryConcurrentTimerRepository({TimerClock? clock})
    : _engine = ConcurrentTimersEngine(
        clock: clock ?? const SystemTimerClock(),
      );

  final ConcurrentTimersEngine _engine;

  @override
  Future<List<ConcurrentTimer>> load() async =>
      List<ConcurrentTimer>.unmodifiable(_engine.timers);

  @override
  Future<List<ConcurrentTimer>> add(String name) async => _engine.add(name);

  @override
  Future<List<ConcurrentTimer>> update(
    String id, {
    String? name,
    int? elapsedMs,
  }) async => _engine.update(id, name: name, elapsedMs: elapsedMs);

  @override
  Future<List<ConcurrentTimer>> start(String id) async => _engine.start(id);

  @override
  Future<List<ConcurrentTimer>> pause(String id) async => _engine.pause(id);

  @override
  Future<List<ConcurrentTimer>> reset(
    String id, {
    bool mainRunning = false,
  }) async => _engine.reset(id, mainRunning: mainRunning);

  @override
  Future<List<ConcurrentTimer>> setEnabled(
    String id,
    bool enabled, {
    required bool mainRunning,
  }) async => _engine.setEnabled(id, enabled, mainRunning: mainRunning);

  @override
  Future<List<ConcurrentTimer>> syncWithMain(bool mainRunning) async =>
      _engine.syncWithMain(mainRunning);

  @override
  Future<List<ConcurrentTimer>> reload() async =>
      List<ConcurrentTimer>.unmodifiable(_engine.timers);

  @override
  Future<List<ConcurrentTimer>> delete(String id) async => _engine.delete(id);

  @override
  Future<void> dispose() async {}
}
