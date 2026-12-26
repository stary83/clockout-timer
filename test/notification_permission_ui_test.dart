import 'package:clockout_timer/data/concurrent_timer_repository.dart';
import 'package:clockout_timer/data/in_memory_timer_repository.dart';
import 'package:clockout_timer/data/local_appearance_repository.dart';
import 'package:clockout_timer/data/preset_repository.dart';
import 'package:clockout_timer/data/timer_repository.dart';
import 'package:clockout_timer/main.dart';
import 'package:clockout_timer/notifications/alert_notifier.dart';
import 'package:clockout_timer/state/concurrent_timers_controller.dart';
import 'package:clockout_timer/state/timer_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_clock.dart';

/// A repository that simulates notification permission being denied.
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
  testWidgets('denied permission shows explanation and still allows timer', (
    tester,
  ) async {
    final repo = DeniedPermissionRepository(clock: FakeClock());
    final controller = TimerController(
      repository: repo,
      alertNotifier: const NoopAlertNotifier(),
    );
    final clock = FakeClock();
    final concurrentController = ConcurrentTimersController(
      repository: InMemoryConcurrentTimerRepository(clock: clock),
      clock: clock,
    );
    addTearDown(() {
      controller.dispose();
      concurrentController.dispose();
      repo.dispose();
    });

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final appearanceRepo = LocalAppearanceRepository(prefs);
    final presetRepo = PresetRepository(prefs);

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ClockoutTimerApp(
        controller: controller,
        concurrentController: concurrentController,
        appearanceRepository: appearanceRepo,
        presetRepository: presetRepo,
      ),
    );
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

  testWidgets(
    'when permission is denied, enable notifications button is shown',
    (tester) async {
      final repo = DeniedPermissionRepository(clock: FakeClock());
      final controller = TimerController(
        repository: repo,
        alertNotifier: const NoopAlertNotifier(),
      );
      final clock = FakeClock();
      final concurrentController = ConcurrentTimersController(
        repository: InMemoryConcurrentTimerRepository(clock: clock),
        clock: clock,
      );
      addTearDown(() {
        controller.dispose();
        concurrentController.dispose();
        repo.dispose();
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final appearanceRepo = LocalAppearanceRepository(prefs);
      final presetRepo = PresetRepository(prefs);

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ClockoutTimerApp(
          controller: controller,
          concurrentController: concurrentController,
          appearanceRepository: appearanceRepo,
          presetRepository: presetRepo,
        ),
      );
      await tester.pumpAndSettle();

      // Open settings sheet
      await tester.tap(find.byTooltip('Alerts & appearance'));
      await tester.pumpAndSettle();

      // When permission is denied, show enable options
      expect(find.text('Enable notifications'), findsOneWidget);
      expect(find.text('Notification settings'), findsOneWidget);
    },
  );
}
