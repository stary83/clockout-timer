import '../notifications/apple_alert_notifier.dart';
import 'local_timer_repository.dart';
import 'timer_repository.dart';

/// Apple-platform repository: same integer timer engine and local persistence
/// as the other non-Android platforms, with iOS notification permission and
/// local zero-crossing alert support.
class AppleTimerRepository extends LocalTimerRepository {
  AppleTimerRepository({
    required super.prefs,
    super.clock,
    required this.alertNotifier,
  });

  final AppleAlertNotifier alertNotifier;

  @override
  Future<NotificationPermissionState> permissionStatus() =>
      alertNotifier.permissionStatus();

  @override
  Future<NotificationPermissionState> requestNotificationPermission() =>
      alertNotifier.requestPermission();

  @override
  Future<void> openNotificationSettings() => alertNotifier.openSettings();
}
