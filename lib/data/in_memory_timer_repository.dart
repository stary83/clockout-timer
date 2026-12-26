import 'dart:async';

import '../domain/clock.dart';
import '../domain/timer_math.dart';
import '../domain/timer_state.dart';
import 'timer_repository.dart';

/// In-memory repository used for widget tests and for bootstrapping the UI
/// before the platform repository is attached. It uses the exact same
/// [TimerEngine] rules as persisted implementations.
class InMemoryTimerRepository implements TimerRepository {
  InMemoryTimerRepository({TimerClock? clock, TimerSnapshot? snapshot})
    : _engine = TimerEngine(
        clock: clock ?? const SystemTimerClock(),
        snapshot: snapshot,
      );

  final TimerEngine _engine;
  final _external = StreamController<TimerStateView>.broadcast();

  @override
  Stream<TimerStateView> get externalChanges => _external.stream;

  @override
  Stream<NotificationPermissionState> get permissionChanges =>
      const Stream<NotificationPermissionState>.empty();

  @override
  Future<TimerStateView> load() async => _engine.view();

  @override
  Future<TimerStateView> start() async => _engine.start();

  @override
  Future<TimerStateView> pause() async => _engine.pause();

  @override
  Future<TimerStateView> reset() async => _engine.reset();

  @override
  Future<TimerStateView> adjust(int deltaMs) async => _engine.adjust(deltaMs);

  @override
  Future<TimerStateView> setMultiplier(int multiplierMicros) async {
    if (!isValidMultiplierMicros(multiplierMicros)) {
      throw ArgumentError.value(multiplierMicros, 'multiplierMicros');
    }
    return _engine.setMultiplier(multiplierMicros);
  }

  @override
  Future<TimerStateView> setMode(TimerMode mode) async => _engine.setMode(mode);

  @override
  Future<TimerStateView> setAlertOptions({
    bool? sound,
    bool? vibration,
  }) async => _engine.setAlertOptions(sound: sound, vibration: vibration);

  @override
  Future<TimerStateView> refresh() async => _engine.refresh();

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
