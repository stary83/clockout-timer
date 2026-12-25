import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notifications/alert_notifier.dart';
import '../notifications/apple_alert_notifier.dart';
import 'android_timer_repository.dart';
import 'apple_timer_repository.dart';
import 'local_appearance_repository.dart';
import 'local_timer_repository.dart';
import 'preset_repository.dart';
import 'timer_repository.dart';

class PlatformTimerComponents {
  const PlatformTimerComponents({
    required this.repository,
    required this.alertNotifier,
    required this.appearanceRepository,
    required this.presetRepository,
  });

  final TimerRepository repository;
  final AlertNotifier alertNotifier;
  final LocalAppearanceRepository appearanceRepository;
  final PresetRepository presetRepository;
}

/// Wires the platform-appropriate repository and alert notifier.
///
/// Android uses native Kotlin for state, ongoing notification, actions and
/// alerts (so Dart-side alert notifier is a no-op there). iOS uses the same
/// pure Dart engine with local SharedPreferences plus a local zero-crossing
/// alert via flutter_local_notifications.
Future<PlatformTimerComponents> createPlatformTimerComponents() async {
  final prefs = await SharedPreferences.getInstance();
  final appearanceRepository = LocalAppearanceRepository(prefs);
  final presetRepository = PresetRepository(prefs);
  if (defaultTargetPlatform == TargetPlatform.android) {
    return PlatformTimerComponents(
      repository: AndroidTimerRepository(),
      alertNotifier: const NoopAlertNotifier(),
      appearanceRepository: appearanceRepository,
      presetRepository: presetRepository,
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
    );
  }
  return PlatformTimerComponents(
    repository: LocalTimerRepository(prefs: prefs),
    alertNotifier: const NoopAlertNotifier(),
    appearanceRepository: appearanceRepository,
    presetRepository: presetRepository,
  );
}