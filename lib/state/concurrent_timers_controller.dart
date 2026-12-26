import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/concurrent_timer_repository.dart';
import '../domain/clock.dart';
import '../domain/concurrent_timer.dart';
import '../domain/timer_math.dart';

/// Derived view of one concurrent timer at the current clock reading.
class ConcurrentTimerView {
  const ConcurrentTimerView({required this.timer, required this.elapsedMs});

  final ConcurrentTimer timer;
  final int elapsedMs;

  String get id => timer.id;
  String get name => timer.name;
  bool get isRunning => timer.isRunning;
  String get formattedElapsed => formatBalanceMs(elapsedMs);
}

/// UI state holder for concurrent timers. The one-second ticker runs only
/// while the app is alive and at least one concurrent timer is running; the
/// elapsed value itself is always derived from persisted time anchors.
class ConcurrentTimersController extends ChangeNotifier {
  ConcurrentTimersController({
    required this.repository,
    required this.clock,
    this.tickInterval = const Duration(seconds: 1),
  });

  final ConcurrentTimerRepository repository;
  final TimerClock clock;
  final Duration tickInterval;

  List<ConcurrentTimer> _timers = const <ConcurrentTimer>[];
  Timer? _ticker;
  bool _disposed = false;
  bool _mainRunning = false;
  bool initialized = false;
  String? errorMessage;

  List<ConcurrentTimerView> get timers {
    final now = clock.read();
    return <ConcurrentTimerView>[
      for (final timer in _timers)
        ConcurrentTimerView(
          timer: timer,
          elapsedMs: computeConcurrentElapsedMs(timer, now),
        ),
    ];
  }

  Future<void> initialize() async {
    try {
      _timers = await repository.load();
      _timers = await repository.syncWithMain(_mainRunning);
      initialized = true;
      _syncTicker();
    } catch (error) {
      errorMessage = error.toString();
    }
    if (!_disposed) notifyListeners();
  }

  /// Re-reads timers from storage (e.g. after changes made from the Android
  /// notification while the app was in the background).
  Future<void> reload() => _run(() => repository.reload());

  /// Aligns all enabled timers with the main timer's running state.
  Future<void> syncWithMainTimer(bool running) async {
    if (_mainRunning == running) return;
    _mainRunning = running;
    if (!initialized) return;
    await _run(() async {
      await repository.reload();
      return repository.syncWithMain(running);
    });
  }

  Future<void> add(String name) => _run(() => repository.add(name));

  Future<void> update(String id, {String? name, int? elapsedMs}) =>
      _run(() => repository.update(id, name: name, elapsedMs: elapsedMs));

  Future<void> setEnabled(String id, bool enabled) =>
      _run(() => repository.setEnabled(id, enabled, mainRunning: _mainRunning));

  Future<void> start(String id) => _run(() => repository.start(id));

  Future<void> pause(String id) => _run(() => repository.pause(id));

  Future<void> reset(String id) =>
      _run(() => repository.reset(id, mainRunning: _mainRunning));

  Future<void> delete(String id) => _run(() => repository.delete(id));

  /// Repaints the derived elapsed values (called on app resume and by the
  /// in-foreground ticker).
  void refresh() {
    if (_disposed) return;
    if (_timers.any((timer) => timer.isRunning)) notifyListeners();
  }

  Future<void> _run(Future<List<ConcurrentTimer>> Function() action) async {
    errorMessage = null;
    try {
      final next = await action();
      if (_disposed) return;
      _timers = next;
      _syncTicker();
    } catch (error) {
      errorMessage = error.toString();
    }
    if (!_disposed) notifyListeners();
  }

  void _syncTicker() {
    final anyRunning = _timers.any((timer) => timer.isRunning);
    if (anyRunning && _ticker == null) {
      _ticker = Timer.periodic(tickInterval, (_) => refresh());
    } else if (!anyRunning && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
