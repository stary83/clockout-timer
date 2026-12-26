import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/clock.dart';
import '../domain/timer_math.dart';
import '../domain/timer_state.dart';
import 'timer_repository.dart';

/// Local-only persistence for platforms without the native Android bridge.
/// Stores the exact same JSON snapshot as the Android native store.
class LocalTimerRepository implements TimerRepository {
  LocalTimerRepository({required this._prefs, TimerClock? clock})
    : _clock = clock ?? const SystemTimerClock();

  static const String storageKey = 'clockout_timer.snapshot.v1';

  final SharedPreferences _prefs;
  final TimerClock _clock;
  final _external = StreamController<TimerStateView>.broadcast();
  TimerEngine? _engine;

  @override
  Stream<TimerStateView> get externalChanges => _external.stream;

  @override
  Stream<NotificationPermissionState> get permissionChanges =>
      const Stream<NotificationPermissionState>.empty();

  TimerSnapshot? _readPersisted() {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return null;
    try {
      return TimerSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(TimerSnapshot snapshot) =>
      _prefs.setString(storageKey, jsonEncode(snapshot.toJson()));

  TimerEngine _ensureEngine() =>
      _engine ??= TimerEngine(clock: _clock, snapshot: _readPersisted());

  Future<TimerStateView> _apply(
    Future<TimerStateView> Function() action,
  ) async {
    final view = await action();
    await _persist(view.snapshot);
    return view;
  }

  @override
  Future<TimerStateView> load() async {
    final engine = _ensureEngine();
    return engine.view();
  }

  @override
  Future<TimerStateView> start() => _apply(() async => _ensureEngine().start());

  @override
  Future<TimerStateView> pause() => _apply(() async => _ensureEngine().pause());

  @override
  Future<TimerStateView> reset() => _apply(() async => _ensureEngine().reset());

  @override
  Future<TimerStateView> adjust(int deltaMs) =>
      _apply(() async => _ensureEngine().adjust(deltaMs));

  @override
  Future<TimerStateView> setMultiplier(int multiplierMicros) async {
    if (!isValidMultiplierMicros(multiplierMicros)) {
      throw ArgumentError.value(multiplierMicros, 'multiplierMicros');
    }
    return _apply(() async => _ensureEngine().setMultiplier(multiplierMicros));
  }

  @override
  Future<TimerStateView> setMode(TimerMode mode) =>
      _apply(() async => _ensureEngine().setMode(mode));

  @override
  Future<TimerStateView> setAlertOptions({bool? sound, bool? vibration}) =>
      _apply(
        () async =>
            _ensureEngine().setAlertOptions(sound: sound, vibration: vibration),
      );

  @override
  Future<TimerStateView> refresh() async {
    final engine = _ensureEngine();
    final before = engine.snapshot;
    final view = engine.refresh();
    // Only write when the zero-crossing alert was disarmed.
    if (view.snapshot != before) {
      await _persist(view.snapshot);
    }
    return view;
  }

  @override
  Future<NotificationPermissionState> permissionStatus() async =>
      NotificationPermissionState.notRequired;

  @override
  Future<NotificationPermissionState> requestNotificationPermission() async =>
      NotificationPermissionState.notRequired;

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> dispose() async {
    await _external.close();
  }
}
