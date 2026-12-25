import 'package:clockout_timer/data/in_memory_timer_repository.dart';
import 'package:clockout_timer/data/timer_repository.dart';
import 'package:clockout_timer/domain/timer_math.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:clockout_timer/main.dart';
import 'package:clockout_timer/notifications/alert_notifier.dart';
import 'package:clockout_timer/state/timer_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

class DeniedPermissionRepository extends InMemoryTimerRepository {
  DeniedPermissionRepository({super.clock});

  NotificationPermissionState state = NotificationPermissionState.denied;

  @override
  Future<NotificationPermissionState> permissionStatus() async => state;

  @override
  Future<NotificationPermissionState> requestNotificationPermission() async =>
      state;
}

void main() {
  testWidgets('denied permission shows explanation and still allows timer',
      (tester) async {
    final repo = DeniedPermissionRepository(clock: FakeClock());
    final controller = TimerController(
      repository: repo,
      alertNotifier: const NoopAlertNotifier(),
    );
    addTearDown(() async {
      controller.dispose();
      await repo.dispose();
    });

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ClockoutTimerApp(controller: controller));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Notifications are off. Timer controls and'),
      findsOneWidget,
    );
    // Timer remains usable even when notification permission is denied.
    await tester.tap(find.byKey(const ValueKey<String>('start-pause-button')));
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsOneWidget);
    expect(controller.view!.isRunning, isTrue);
  });

  testWidgets('sound and vibration alerts can be disabled independently',
      (tester) async {
    final harness = WidgetHarness(
      clock: FakeClock(),
      snapshot: TimerSnapshot(
        balanceMs: 60000,
        anchorEpochMs: 1000000000000,
        anchorMonotonicMs: 0,
        bootId: 'boot-1',
        isRunning: false,
        multiplierMicros: multiplierScale,
        zeroAlertArmed: true,
        alertSoundEnabled: false,
        alertVibrationEnabled: true,
      ),
    );
    await harness.pump(tester);
    await harness.tapFinder(
        tester, find.byTooltip('Alerts & notifications'));
    final switches = find.byType(Switch);
    expect(tester.widget<Switch>(switches.at(0)).value, isFalse);
    expect(tester.widget<Switch>(switches.at(1)).value, isTrue);
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();
    expect(harness.controller.view!.snapshot.alertVibrationEnabled, isFalse);
    expect(harness.controller.view!.snapshot.alertSoundEnabled, isFalse);
  });
}
