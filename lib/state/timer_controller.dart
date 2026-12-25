import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/preset.dart';
import '../data/timer_repository.dart';
import '../domain/timer_math.dart';
import '../domain/timer_state.dart';
import '../notifications/alert_notifier.dart';

/// UI state holder. Ticks once per second *only while the app is alive* to
/// repaint the digits; the underlying balance is always derived from anchors,
/// never accumulated one second at a time.
class TimerController extends ChangeNotifier {
  TimerController({
    required this.repository,
    required this.alertNotifier,
    this.tickInterval = const Duration(seconds: 1),
  });

  final TimerRepository repository;
  final AlertNotifier alertNotifier;
  final Duration tickInterval;

  TimerStateView? view;
  NotificationPermissionState permissionState =
      NotificationPermissionState.notRequired;
  String? errorMessage;
  bool initialized = false;

  StreamSubscription<TimerStateView>? _externalSubscription;
  StreamSubscription<NotificationPermissionState>? _permissionSubscription;
  Timer? _ticker;
  bool _disposed = false;

  bool get isRunning => view?.isRunning ?? false;
  int get balanceMs => view?.balanceMs ?? 0;
  int get multiplierMicros =>
      view?.multiplierMicros ?? multiplierScale;

  Future<void> initialize() async {
    await _run(() async {
      view = await repository.load();
      permissionState = await repository.permissionStatus();
      initialized = true;
    });
    _externalSubscription = repository.externalChanges.listen((event) {
      if (_disposed) return;
      view = event;
      notifyListeners();
    });
    _permissionSubscription = repository.permissionChanges.listen((status) {
      if (_disposed) return;
      permissionState = status;
      notifyListeners();
    });
    _ticker = Timer.periodic(tickInterval, (_) => refresh());
  }

  Future<void> refresh() => _run(() async {
        final next = await repository.refresh();
        view = next;
        if (next.zeroCrossingAlert) {
          await alertNotifier.showZeroCrossingAlert(
            soundEnabled: next.snapshot.alertSoundEnabled,
            vibrationEnabled: next.snapshot.alertVibrationEnabled,
            formattedBalance: formatBalanceMs(next.balanceMs),
          );
        }
      });

  Future<void> toggleStartPause() =>
      isRunning ? pause() : start();

  Future<void> start() => _run(() async {
        permissionState = await repository.requestNotificationPermission();
        view = await repository.start();
      });

  Future<void> pause() => _run(() async {
        view = await repository.pause();
      });

  Future<void> reset() => _run(() async {
        view = await repository.reset();
      });

  Future<void> adjust(int deltaMs) => _run(() async {
        final next = await repository.adjust(deltaMs);
        view = next;
        if (next.zeroCrossingAlert) {
          await alertNotifier.showZeroCrossingAlert(
            soundEnabled: next.snapshot.alertSoundEnabled,
            vibrationEnabled: next.snapshot.alertVibrationEnabled,
            formattedBalance: formatBalanceMs(next.balanceMs),
          );
        }
      });

  Future<void> setMultiplier(int micros) => _run(() async {
        view = await repository.setMultiplier(micros);
      });

  /// Applies a preset to the timer.
  ///
  /// If the preset has a different multiplier, settles elapsed time with the
  /// old rate first, then applies the new rate.
  /// [PresetAction.add] adds the duration to the current balance.
  /// [PresetAction.set] sets the balance to the preset duration.
  Future<void> applyPreset(Preset preset) => _run(() async {
        // If the preset has a different multiplier, apply it first.
        // This settles elapsed time with the old rate before re-anchoring.
        if (preset.multiplierMicros != multiplierMicros) {
          view = await repository.setMultiplier(preset.multiplierMicros);
        }

        final currentBalance = view?.balanceMs ?? 0;

        final deltaMs = switch (preset.action) {
          PresetAction.add => preset.durationMs,
          PresetAction.set => preset.durationMs - currentBalance,
        };

        if (deltaMs != 0) {
          final next = await repository.adjust(deltaMs);
          view = next;
          if (next.zeroCrossingAlert) {
            await alertNotifier.showZeroCrossingAlert(
              soundEnabled: next.snapshot.alertSoundEnabled,
              vibrationEnabled: next.snapshot.alertVibrationEnabled,
              formattedBalance: formatBalanceMs(next.balanceMs),
            );
          }
        }
      });

  Future<void> setAlertOptions({bool? sound, bool? vibration}) => _run(() async {
        view = await repository.setAlertOptions(
          sound: sound,
          vibration: vibration,
        );
      });

  Future<void> requestNotificationPermissionViaUI() => _run(() async {
        permissionState = await repository.requestNotificationPermission();
      });

  Future<void> openNotificationSettings() async {
    await repository.openNotificationSettings();
    await refreshPermission();
  }

  Future<void> refreshPermission() => _run(() async {
        permissionState = await repository.permissionStatus();
      });

  Future<void> _run(Future<void> Function() action) async {
    errorMessage = null;
    try {
      await action();
    } catch (error) {
      errorMessage = error.toString();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _externalSubscription?.cancel();
    _permissionSubscription?.cancel();
    super.dispose();
  }
}
