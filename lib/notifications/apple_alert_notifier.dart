import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/timer_repository.dart';
import 'alert_notifier.dart';

/// Closest supported equivalent to Android's native zero-crossing alert on
/// iOS/macOS: a local UNUserNotificationCenter alert while the app is alive.
///
/// iOS has no foreground-service ongoing notification and does not guarantee
/// that notification actions execute after termination, so Android parity is
/// not claimed. iOS also provides no API to vibrate for standard local
/// notifications; vibration is governed by system settings.
class AppleAlertNotifier implements AlertNotifier {
  AppleAlertNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int zeroCrossingAlertId = 2002;
  final FlutterLocalNotificationsPlugin _plugin;

  Future<void> initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<NotificationPermissionState> permissionStatus() async {
    final options = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.checkPermissions();
    if (options == null) return NotificationPermissionState.notRequired;
    return options.isAlertEnabled
        ? NotificationPermissionState.granted
        : NotificationPermissionState.denied;
  }

  Future<NotificationPermissionState> requestPermission() async {
    final granted =
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true) ??
        false;
    return granted
        ? NotificationPermissionState.granted
        : NotificationPermissionState.denied;
  }

  Future<void> openSettings() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.openAppNotificationSettings();
  }

  @override
  Future<void> showZeroCrossingAlert({
    required bool soundEnabled,
    required bool vibrationEnabled,
    required String formattedBalance,
  }) async {
    // vibrateEnabled is accepted for interface parity; iOS does not expose
    // vibration for standard local notifications via API.
    await _plugin.show(
      id: zeroCrossingAlertId,
      title: 'Clock-out time reached',
      body: 'Balance $formattedBalance',
      notificationDetails: NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: soundEnabled,
          interruptionLevel: InterruptionLevel.active,
        ),
      ),
      payload: formattedBalance,
    );
  }

  @override
  Future<void> dispose() async {}
}
