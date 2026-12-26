import 'package:clockout_timer/data/android_timer_repository.dart';
import 'package:clockout_timer/data/timer_repository.dart';
import 'package:clockout_timer/domain/timer_math.dart';
import 'package:clockout_timer/domain/timer_state.dart';
import 'package:clockout_timer/state/timer_controller.dart';
import 'package:clockout_timer/notifications/alert_notifier.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_clock.dart';

/// Emulates the Kotlin MethodChannel protocol using the pure Dart engine, so
/// channel mapping, permission states and external-change streaming are tested.
class FakeAndroidBridge {
  FakeAndroidBridge({this.permission = 'granted'}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, _handle);
  }

  static const MethodChannel _channel = MethodChannel('clockout_timer/timer');
  final FakeClock clock = FakeClock();
  late final TimerEngine engine = TimerEngine(clock: clock);
  String permission;
  int openSettingsCalls = 0;

  Map<String, dynamic> _map(TimerStateView view) => <String, dynamic>{
    'snapshot': view.snapshot.toJson(),
    'balanceMs': view.balanceMs,
    'now': <String, dynamic>{
      'epochMs': view.now.epochMs,
      'monotonicMs': view.now.monotonicMs,
      'bootId': view.now.bootId,
    },
    'zeroCrossingAlert': view.zeroCrossingAlert,
  };

  Future<dynamic> _handle(MethodCall call) async {
    switch (call.method) {
      case 'getState':
      case 'refresh':
        return _map(engine.refresh());
      case 'start':
      case 'resume':
        return _map(engine.start());
      case 'pause':
        return _map(engine.pause());
      case 'reset':
        return _map(engine.reset());
      case 'adjust':
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        return _map(engine.adjust((args['deltaMs'] as num).toInt()));
      case 'setMultiplier':
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        return _map(
          engine.setMultiplier((args['multiplierMicros'] as num).toInt()),
        );
      case 'setMode':
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        return _map(
          engine.setMode(TimerMode.fromWire(args['mode'] as String?)),
        );
      case 'setAlertOptions':
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        return _map(
          engine.setAlertOptions(
            sound: args['sound'] as bool?,
            vibration: args['vibration'] as bool?,
          ),
        );
      case 'permissionStatus':
      case 'requestNotificationPermission':
        return permission;
      case 'openNotificationSettings':
        openSettingsCalls++;
        return null;
      default:
        throw MissingPluginException(call.method);
    }
  }

  /// Simulates an OS notification action processed by TimerActionReceiver
  /// while the app is in the background or terminated.
  Future<void> notificationAction(String action) async {
    final TimerStateView view = switch (action) {
      'PAUSE' => engine.pause(),
      'RESUME' => engine.start(),
      'ADD_5' => engine.adjust(5 * 60000),
      'SUB_5' => engine.adjust(-5 * 60000),
      'ZERO_ALARM' => engine.refresh(),
      _ => throw ArgumentError(action),
    };
    final codec = const StandardMethodCodec();
    final message = codec.encodeMethodCall(
      MethodCall('onExternalStateChange', _map(view)),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(_channel.name, message, (_) {});
  }

  Future<void> dispose() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'notification actions update the same persisted state as the UI',
    () async {
      final bridge = FakeAndroidBridge();
      final repo = AndroidTimerRepository();
      addTearDown(() async {
        await repo.dispose();
        await bridge.dispose();
      });

      await repo.adjust(10 * 60000);
      await repo.start();
      bridge.clock.advance(const Duration(minutes: 1));
      expect((await repo.refresh()).balanceMs, 9 * 60000);

      // +5 min from notification.
      await bridge.notificationAction('ADD_5');
      expect((await repo.refresh()).balanceMs, 14 * 60000);

      // −5 min from notification.
      await bridge.notificationAction('SUB_5');
      expect((await repo.refresh()).balanceMs, 9 * 60000);

      // Pause from notification freezes balance.
      await bridge.notificationAction('PAUSE');
      bridge.clock.advance(const Duration(hours: 1));
      expect((await repo.refresh()).balanceMs, 9 * 60000);

      // Resume from notification continues counting.
      await bridge.notificationAction('RESUME');
      bridge.clock.advance(const Duration(minutes: 1));
      expect((await repo.refresh()).balanceMs, 8 * 60000);
    },
  );

  test('external state changes propagate to the UI controller', () async {
    final bridge = FakeAndroidBridge();
    final repo = AndroidTimerRepository();
    final controller = TimerController(
      repository: repo,
      alertNotifier: const NoopAlertNotifier(),
    );
    addTearDown(() async {
      controller.dispose();
      await repo.dispose();
      await bridge.dispose();
    });

    await controller.initialize();
    await controller.adjust(10 * 60000);
    await controller.start();
    expect(controller.balanceMs, 10 * 60000);

    await bridge.notificationAction('SUB_5');
    await Future<void>.delayed(Duration.zero);
    expect(controller.balanceMs, 5 * 60000);
    expect(controller.isRunning, isTrue);
  });

  test('zero-crossing alert fires once via external alarm', () async {
    final bridge = FakeAndroidBridge();
    final repo = AndroidTimerRepository();
    final controller = TimerController(
      repository: repo,
      alertNotifier: const NoopAlertNotifier(),
    );
    addTearDown(() async {
      controller.dispose();
      await repo.dispose();
      await bridge.dispose();
    });

    await controller.initialize();
    await controller.adjust(Duration(seconds: 10).inMilliseconds);
    await controller.setMultiplier(2000000);
    await controller.start();

    bridge.clock.advance(
      const Duration(seconds: 6),
    ); // 12 balance-seconds -> −2s
    await bridge.notificationAction('ZERO_ALARM');
    await Future<void>.delayed(Duration.zero);
    expect(controller.balanceMs, -2000);
    expect(controller.view!.snapshot.zeroAlertArmed, isFalse);
  });

  test('permission denied and unavailable are mapped correctly', () async {
    final bridge = FakeAndroidBridge(permission: 'denied');
    final repo = AndroidTimerRepository();
    final controller = TimerController(
      repository: repo,
      alertNotifier: const NoopAlertNotifier(),
    );
    addTearDown(() async {
      controller.dispose();
      await repo.dispose();
      await bridge.dispose();
    });

    await controller.initialize();
    expect(controller.permissionState, NotificationPermissionState.denied);
    await controller.requestNotificationPermissionViaUI();
    expect(controller.permissionState, NotificationPermissionState.denied);

    bridge.permission = 'granted';
    await controller.requestNotificationPermissionViaUI();
    expect(controller.permissionState, NotificationPermissionState.granted);

    await controller.openNotificationSettings();
    expect(bridge.openSettingsCalls, 1);

    bridge.permission = 'notRequired';
    await controller.refreshPermission();
    expect(controller.permissionState, NotificationPermissionState.notRequired);
  });

  test('multiplier is validated before reaching native bridge', () async {
    final bridge = FakeAndroidBridge();
    final repo = AndroidTimerRepository();
    addTearDown(() async {
      await repo.dispose();
      await bridge.dispose();
    });

    expect(parseMultiplier('2.5'), 2500000);
    await expectLater(repo.setMultiplier(999), throwsA(isA<ArgumentError>()));
    await repo.setMultiplier(4000000);
    expect((await repo.refresh()).multiplierMicros, 4000000);
  });

  test(
    'mode mapping switches mode, preserves value and keeps running',
    () async {
      final bridge = FakeAndroidBridge();
      final repo = AndroidTimerRepository();
      addTearDown(() async {
        await repo.dispose();
        await bridge.dispose();
      });

      await repo.adjust(5 * 60000);
      await repo.start();
      bridge.clock.advance(const Duration(minutes: 1));
      expect((await repo.refresh()).balanceMs, 4 * 60000);

      final switched = await repo.setMode(TimerMode.countup);
      expect(switched.mode, TimerMode.countup);
      expect(switched.balanceMs, 4 * 60000);
      expect(switched.isRunning, isTrue);
      bridge.clock.advance(const Duration(seconds: 30));
      expect((await repo.refresh()).balanceMs, 4 * 60000 + 30000);

      // Notification actions still update the same persisted state.
      await bridge.notificationAction('SUB_5');
      expect((await repo.refresh()).balanceMs, 4 * 60000 + 30000 - 5 * 60000);
      await bridge.notificationAction('PAUSE');
      await bridge.notificationAction('RESUME');
      bridge.clock.advance(const Duration(seconds: 10));
      expect(
        (await repo.refresh()).balanceMs,
        4 * 60000 + 30000 - 5 * 60000 + 10000,
      );
    },
  );

  test('count-up mode does not fire the zero-crossing alarm', () async {
    final bridge = FakeAndroidBridge();
    final repo = AndroidTimerRepository();
    addTearDown(() async {
      await repo.dispose();
      await bridge.dispose();
    });

    await repo.adjust(-10000);
    await repo.setMode(TimerMode.countup);
    await repo.start();
    bridge.clock.advance(const Duration(seconds: 15));
    await bridge.notificationAction('ZERO_ALARM');
    final result = await repo.refresh();
    expect(result.balanceMs, 5000);
    expect(result.zeroCrossingAlert, isFalse);
    expect(result.snapshot.zeroAlertArmed, isTrue);
  });

  test('countdown zero alarm fires once and disarms', () async {
    final bridge = FakeAndroidBridge();
    final repo = AndroidTimerRepository();
    addTearDown(() async {
      await repo.dispose();
      await bridge.dispose();
    });

    await repo.adjust(10000);
    await repo.start();
    bridge.clock.advance(const Duration(seconds: 12));
    final first = await repo.refresh();
    expect(first.zeroCrossingAlert, isTrue);
    expect(first.snapshot.zeroAlertArmed, isFalse);
    bridge.clock.advance(const Duration(seconds: 10));
    final second = await repo.refresh();
    expect(second.zeroCrossingAlert, isFalse);
    expect(second.balanceMs, -12000);
  });
}
