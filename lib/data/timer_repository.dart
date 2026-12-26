import 'dart:async';

import '../domain/timer_state.dart';

/// Permission state for OS notifications.
enum NotificationPermissionState {
  granted,
  denied,

  /// Notifications are not required or not supported on this OS version.
  notRequired,
}

/// Platform boundary for timer state, notification permissions and external
/// changes triggered by notification actions.
///
/// Both the app UI and OS notification actions must go through the same
/// implementation so they share one persisted state.
abstract class TimerRepository {
  Future<TimerStateView> load();
  Future<TimerStateView> start();
  Future<TimerStateView> pause();
  Future<TimerStateView> reset();
  Future<TimerStateView> adjust(int deltaMs);
  Future<TimerStateView> setMultiplier(int multiplierMicros);
  Future<TimerStateView> setMode(TimerMode mode);
  Future<TimerStateView> setAlertOptions({bool? sound, bool? vibration});
  Future<TimerStateView> refresh();

  Future<NotificationPermissionState> permissionStatus();
  Future<NotificationPermissionState> requestNotificationPermission();
  Future<void> openNotificationSettings();

  /// Emits when state was changed outside the UI (e.g. a notification action).
  Stream<TimerStateView> get externalChanges;

  /// Emits when OS notification permission changes externally.
  Stream<NotificationPermissionState> get permissionChanges;

  Future<void> dispose();
}
