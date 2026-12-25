/// User-facing zero-crossing alert.
///
/// On Android the native receiver/alarm owns the alert (so it also works when
/// the Dart process is not running) and this notifier is a no-op. On other
/// platforms the Dart-side notifier displays the closest supported local alert.
abstract class AlertNotifier {
  Future<void> showZeroCrossingAlert({
    required bool soundEnabled,
    required bool vibrationEnabled,
    required String formattedBalance,
  });

  Future<void> dispose();
}

class NoopAlertNotifier implements AlertNotifier {
  const NoopAlertNotifier();

  @override
  Future<void> showZeroCrossingAlert({
    required bool soundEnabled,
    required bool vibrationEnabled,
    required String formattedBalance,
  }) async {}

  @override
  Future<void> dispose() async {}
}
