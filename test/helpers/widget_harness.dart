import 'package:clockout_timer/data/concurrent_timer_repository.dart';
import 'package:clockout_timer/data/in_memory_timer_repository.dart';
import 'package:clockout_timer/data/local_appearance_repository.dart';
import 'package:clockout_timer/data/preset_repository.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:clockout_timer/main.dart';
import 'package:clockout_timer/notifications/alert_notifier.dart';
import 'package:clockout_timer/state/concurrent_timers_controller.dart';
import 'package:clockout_timer/state/timer_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_clock.dart';

class RecordingAlertNotifier implements AlertNotifier {
  int alertCount = 0;

  @override
  Future<void> showZeroCrossingAlert({
    required bool soundEnabled,
    required bool vibrationEnabled,
    required String formattedBalance,
  }) async {
    alertCount++;
  }

  @override
  Future<void> dispose() async {}
}

class WidgetHarness {
  WidgetHarness({FakeClock? clock, this.snapshot})
    : clock = clock ?? FakeClock() {
    // Initialize with empty SharedPreferences for appearance settings
    SharedPreferences.setMockInitialValues({});
    repository = InMemoryTimerRepository(clock: this.clock, snapshot: snapshot);
    notifier = RecordingAlertNotifier();
    controller = TimerController(
      repository: repository,
      alertNotifier: notifier,
    );
    concurrentRepository = InMemoryConcurrentTimerRepository(clock: this.clock);
    concurrentController = ConcurrentTimersController(
      repository: concurrentRepository,
      clock: this.clock,
    );
    addTearDown(controller.dispose);
    addTearDown(concurrentController.dispose);
  }

  final FakeClock clock;
  final TimerSnapshot? snapshot;
  late final InMemoryTimerRepository repository;
  late final RecordingAlertNotifier notifier;
  late final TimerController controller;
  late final InMemoryConcurrentTimerRepository concurrentRepository;
  late final ConcurrentTimersController concurrentController;

  Future<void> pump(WidgetTester tester) async {
    // Typical phone-sized logical viewport.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final prefs = await SharedPreferences.getInstance();
    final appearanceRepo = LocalAppearanceRepository(prefs);
    final presetRepo = PresetRepository(prefs);

    await tester.pumpWidget(
      ClockoutTimerApp(
        controller: controller,
        concurrentController: concurrentController,
        appearanceRepository: appearanceRepo,
        presetRepository: presetRepo,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Scrolls a widget into view before tapping (the main screen is scrollable).
  Future<void> tapFinder(WidgetTester tester, Finder finder) async {
    final scrollable = find.byType(SingleChildScrollView).first;
    for (
      var attempt = 0;
      attempt < 12 && finder.evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(scrollable, const Offset(0, -180));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapFinder(tester, find.text(text));

  Future<void> advance(WidgetTester tester, Duration duration) async {
    clock.advance(duration);
    // Timer.periodic ticks once per second; pumping the whole duration with
    // FakeAsync fires all intermediate ticks without real waiting.
    await tester.pump(duration);
    await tester.pumpAndSettle();
  }
}
