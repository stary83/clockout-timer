import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/clock.dart';
import '../domain/timer_math.dart';
import '../domain/timer_state.dart';
import 'timer_repository.dart';

/// Dart side of the Android native timer store.
///
/// All state reads and writes go through the MethodChannel to Kotlin, so UI
/// actions and OS notification actions operate on the exact same persisted
/// SharedPreferences snapshot — including when the Dart process is not alive.
class AndroidTimerRepository implements TimerRepository {
  AndroidTimerRepository() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const MethodChannel _channel = MethodChannel('clockout_timer/timer');

  final _external = StreamController<TimerStateView>.broadcast();
  final _permission = StreamController<NotificationPermissionState>.broadcast();

  @override
  Stream<TimerStateView> get externalChanges => _external.stream;

  @override
  Stream<NotificationPermissionState> get permissionChanges =>
      _permission.stream;

  static NotificationPermissionState _parsePermission(String? value) {
    switch (value) {
      case 'granted':
        return NotificationPermissionState.granted;
      case 'denied':
        return NotificationPermissionState.denied;
      default:
        return NotificationPermissionState.notRequired;
    }
  }

  static TimerStateView _viewFromMap(Map<dynamic, dynamic> map) {
    final snapshot = TimerSnapshot.fromJson(
      Map<String, dynamic>.from(map['snapshot'] as Map),
    );
    final nowMap = Map<dynamic, dynamic>.from(map['now'] as Map);
    final now = ClockReading(
      epochMs: (nowMap['epochMs'] as num).toInt(),
      monotonicMs: (nowMap['monotonicMs'] as num?)?.toInt(),
      bootId: nowMap['bootId'] as String?,
    );
    return TimerStateView(
      snapshot: snapshot,
      balanceMs: (map['balanceMs'] as num).toInt(),
      now: now,
      zeroCrossingAlert: map['zeroCrossingAlert'] == true,
    );
  }

  Future<TimerStateView> _invoke(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    final map = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      method,
      args,
    );
    if (map == null) {
      throw StateError('Native timer bridge returned null for $method');
    }
    return _viewFromMap(map);
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onExternalStateChange':
        if (call.arguments is Map) {
          _external.add(
            _viewFromMap(Map<dynamic, dynamic>.from(call.arguments as Map)),
          );
        }
      case 'onPermissionChanged':
        _permission.add(_parsePermission(call.arguments as String?));
    }
    return null;
  }

  @override
  Future<TimerStateView> load() => _invoke('getState');

  @override
  Future<TimerStateView> start() => _invoke('start');

  @override
  Future<TimerStateView> pause() => _invoke('pause');

  @override
  Future<TimerStateView> reset() => _invoke('reset');

  @override
  Future<TimerStateView> adjust(int deltaMs) =>
      _invoke('adjust', <String, dynamic>{'deltaMs': deltaMs});

  @override
  Future<TimerStateView> setMultiplier(int multiplierMicros) async {
    if (!isValidMultiplierMicros(multiplierMicros)) {
      throw ArgumentError.value(multiplierMicros, 'multiplierMicros');
    }
    return _invoke('setMultiplier', <String, dynamic>{
      'multiplierMicros': multiplierMicros,
    });
  }

  @override
  Future<TimerStateView> setMode(TimerMode mode) =>
      _invoke('setMode', <String, dynamic>{'mode': mode.wireName});

  @override
  Future<TimerStateView> setAlertOptions({bool? sound, bool? vibration}) =>
      _invoke('setAlertOptions', <String, dynamic>{
        'sound': ?sound,
        'vibration': ?vibration,
      });

  @override
  Future<TimerStateView> refresh() => _invoke('refresh');

  @override
  Future<NotificationPermissionState> permissionStatus() async =>
      _parsePermission(await _channel.invokeMethod<String>('permissionStatus'));

  @override
  Future<NotificationPermissionState> requestNotificationPermission() async =>
      _parsePermission(
        await _channel.invokeMethod<String>('requestNotificationPermission'),
      );

  @override
  Future<void> openNotificationSettings() =>
      _channel.invokeMethod<void>('openNotificationSettings');

  @override
  Future<void> dispose() async {
    _channel.setMethodCallHandler(null);
    await _external.close();
    await _permission.close();
  }
}
