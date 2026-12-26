import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notifications/alert_notifier.dart';
import '../notifications/apple_alert_notifier.dart';
import 'android_timer_repository.dart';
import 'apple_timer_repository.dart';
import 'concurrent_timer_repository.dart';
import 'local_appearance_repository.dart';
import 'local_timer_repository.dart';
import 'preset_repository.dart';
import 'timer_repository.dart';
import '../domain/clock.dart';

class PlatformTimerComponents {
  const PlatformTimerComponents({
    required this.repository,
    required this.alertNotifier,
    required this.appearanceRepository,
    required this.presetRepository,
    required this.concurrentTimerRepository,
    required this.clock,
  });

  final TimerRepository repository;
  final AlertNotifier alertNotifier;
  final LocalAppearanceRepository appearanceRepository;
  final PresetRepository presetRepository;
  final ConcurrentTimerRepository concurrentTimerRepository;
  final TimerClock clock;
}

/// Wires the platform-appropriate repository and alert notifier.
///
/// Android uses native Kotlin for main-timer state, ongoing notification,
/// actions and alerts (so the Dart-side alert notifier is a no-op there).
/// Concurrent timers use local SharedPreferences on every platform.
Future<PlatformTimerComponents> createPlatformTimerComponents() async {
  final prefs = await SharedPreferences.getInstance();
  final appearanceRepository = LocalAppearanceRepository(prefs);
  final presetRepository = PresetRepository(prefs);
  const clock = SystemTimerClock();
  final concurrentTimerRepository = LocalConcurrentTimerRepository(
    prefs,
    clock: clock,
  );
  if (defaultTargetPlatform == TargetPlatform.android) {
    return PlatformTimerComponents(
      repository: AndroidTimerRepository(),
      alertNotifier: const NoopAlertNotifier(),
      appearanceRepository: appearanceRepository,
      presetRepository: presetRepository,
      concurrentTimerRepository: concurrentTimerRepository,
      clock: clock,
    );
  }
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    final notifier = AppleAlertNotifier();
    await notifier.initialize();
    return PlatformTimerComponents(
      repository: AppleTimerRepository(prefs: prefs, alertNotifier: notifier),
      alertNotifier: notifier,
      appearanceRepository: appearanceRepository,
      presetRepository: presetRepository,
      concurrentTimerRepository: concurrentTimerRepository,
      clock: clock,
    );
  }
  return PlatformTimerComponents(
    repository: LocalTimerRepository(prefs: prefs, clock: clock),
    alertNotifier: const NoopAlertNotifier(),
    appearanceRepository: appearanceRepository,
    presetRepository: presetRepository,
    concurrentTimerRepository: concurrentTimerRepository,
    clock: clock,
  );
}
