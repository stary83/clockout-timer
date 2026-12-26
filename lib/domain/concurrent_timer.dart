import 'clock.dart';
import 'timer_math.dart' show maxInt64;

/// A user-created concurrent count-up timer. It always counts elapsed real
/// time upward at exactly 1× and never inherits the main timer's mode or
/// multiplier.
class ConcurrentTimer {
  const ConcurrentTimer({
    required this.id,
    required this.name,
    required this.elapsedMs,
    required this.anchorEpochMs,
    this.anchorMonotonicMs,
    this.bootId,
    required this.isRunning,
    this.enabled = false,
  });

  factory ConcurrentTimer.fromJson(Map<String, dynamic> json) =>
      ConcurrentTimer(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        elapsedMs: (json['elapsedMs'] as num?)?.toInt() ?? 0,
        anchorEpochMs: (json['anchorEpochMs'] as num?)?.toInt() ?? 0,
        anchorMonotonicMs: (json['anchorMonotonicMs'] as num?)?.toInt(),
        bootId: json['bootId'] as String?,
        isRunning: json['isRunning'] as bool? ?? false,
        enabled: json['enabled'] as bool? ?? false,
      );

  final String id;
  final String name;
  final int elapsedMs;
  final int anchorEpochMs;
  final int? anchorMonotonicMs;
  final String? bootId;
  final bool isRunning;

  /// When true, this timer runs while the main timer runs.
  final bool enabled;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'elapsedMs': elapsedMs,
    'anchorEpochMs': anchorEpochMs,
    'anchorMonotonicMs': anchorMonotonicMs,
    'bootId': bootId,
    'isRunning': isRunning,
    'enabled': enabled,
  };

  ConcurrentTimer copyWith({
    String? name,
    int? elapsedMs,
    int? anchorEpochMs,
    int? anchorMonotonicMs,
    bool clearMonotonic = false,
    String? bootId,
    bool? isRunning,
    bool? enabled,
  }) => ConcurrentTimer(
    id: id,
    name: name ?? this.name,
    elapsedMs: elapsedMs ?? this.elapsedMs,
    anchorEpochMs: anchorEpochMs ?? this.anchorEpochMs,
    anchorMonotonicMs: clearMonotonic
        ? null
        : (anchorMonotonicMs ?? this.anchorMonotonicMs),
    bootId: bootId ?? this.bootId,
    isRunning: isRunning ?? this.isRunning,
    enabled: enabled ?? this.enabled,
  );

  @override
  bool operator ==(Object other) =>
      other is ConcurrentTimer &&
      other.id == id &&
      other.name == name &&
      other.elapsedMs == elapsedMs &&
      other.anchorEpochMs == anchorEpochMs &&
      other.anchorMonotonicMs == anchorMonotonicMs &&
      other.bootId == bootId &&
      other.isRunning == isRunning &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    elapsedMs,
    anchorEpochMs,
    anchorMonotonicMs,
    bootId,
    isRunning,
    enabled,
  );

  @override
  String toString() => 'ConcurrentTimer($toJson)';
}

int _clampElapsed(int value) {
  const max = maxInt64 - 1000;
  if (value > max) return max;
  if (value < 0) return 0;
  return value;
}

/// Elapsed real milliseconds since the timer's anchor. Uses the monotonic
/// clock when both readings belong to the same boot, and wall clock otherwise.
/// Backward jumps are treated as zero elapsed time.
int concurrentElapsedRealMs(ConcurrentTimer timer, ClockReading now) {
  if (!timer.isRunning) return 0;
  final sameBoot =
      timer.bootId != null && now.bootId != null && timer.bootId == now.bootId;
  if (sameBoot && timer.anchorMonotonicMs != null && now.monotonicMs != null) {
    final delta = now.monotonicMs! - timer.anchorMonotonicMs!;
    return delta > 0 ? delta : 0;
  }
  final delta = now.epochMs - timer.anchorEpochMs;
  return delta > 0 ? delta : 0;
}

/// Total accumulated elapsed time at [now], derived from the anchor in one
/// integer calculation (never a per-second loop).
int computeConcurrentElapsedMs(ConcurrentTimer timer, ClockReading now) {
  if (!timer.isRunning) return timer.elapsedMs;
  return _clampElapsed(timer.elapsedMs + concurrentElapsedRealMs(timer, now));
}

/// Settles elapsed time and re-anchors at [now].
ConcurrentTimer settleConcurrentTimer(ConcurrentTimer timer, ClockReading now) {
  if (!timer.isRunning) return timer;
  return timer.copyWith(
    elapsedMs: computeConcurrentElapsedMs(timer, now),
    anchorEpochMs: now.epochMs,
    anchorMonotonicMs: now.monotonicMs,
    clearMonotonic: now.monotonicMs == null,
    bootId: now.bootId,
  );
}

/// Pure engine for concurrent timers. All mutations settle elapsed time using
/// time anchors first and leave every other timer untouched.
class ConcurrentTimersEngine {
  ConcurrentTimersEngine({required this.clock, List<ConcurrentTimer>? timers})
    : _timers = List<ConcurrentTimer>.of(timers ?? const <ConcurrentTimer>[]);

  final TimerClock clock;
  final List<ConcurrentTimer> _timers;
  int _seq = 0;

  List<ConcurrentTimer> get timers =>
      List<ConcurrentTimer>.unmodifiable(_timers);

  String _newId(ClockReading now) => 'ct-${now.epochMs}-${_seq++}';

  int _indexOf(String id) {
    final index = _timers.indexWhere((timer) => timer.id == id);
    if (index < 0) {
      throw StateError('Unknown concurrent timer: $id');
    }
    return index;
  }

  String _validateName(String raw) {
    final name = raw.trim();
    if (name.isEmpty) {
      throw ArgumentError.value(raw, 'name', 'Name is required');
    }
    return name;
  }

  List<ConcurrentTimer> add(String name) {
    final now = clock.read();
    final timer = ConcurrentTimer(
      id: _newId(now),
      name: _validateName(name),
      elapsedMs: 0,
      anchorEpochMs: now.epochMs,
      anchorMonotonicMs: now.monotonicMs,
      bootId: now.bootId,
      isRunning: false,
    );
    _timers.add(timer);
    return timers;
  }

  /// Renames and/or sets the accumulated elapsed time. Setting a negative
  /// time is rejected; elapsed time is settled at [now] before any change.
  List<ConcurrentTimer> update(String id, {String? name, int? elapsedMs}) {
    final now = clock.read();
    final index = _indexOf(id);
    var timer = settleConcurrentTimer(_timers[index], now);
    if (name != null) {
      timer = timer.copyWith(name: _validateName(name));
    }
    if (elapsedMs != null) {
      if (elapsedMs < 0) {
        throw ArgumentError.value(elapsedMs, 'elapsedMs', 'Must be >= 0');
      }
      timer = timer.copyWith(
        elapsedMs: elapsedMs < maxInt64 ? elapsedMs : maxInt64,
      );
    }
    timer = timer.copyWith(
      anchorEpochMs: now.epochMs,
      anchorMonotonicMs: now.monotonicMs,
      clearMonotonic: now.monotonicMs == null,
      bootId: now.bootId,
    );
    _timers[index] = timer;
    return timers;
  }

  /// Turns the follow-main toggle on or off. When on, the timer runs while
  /// the main timer runs; when off, it is paused.
  List<ConcurrentTimer> setEnabled(
    String id,
    bool enabled, {
    required bool mainRunning,
  }) {
    final now = clock.read();
    final index = _indexOf(id);
    final current = _timers[index];
    if (current.enabled == enabled) return timers;
    var timer = settleConcurrentTimer(current, now);
    final shouldRun = enabled && mainRunning;
    timer = timer.copyWith(
      enabled: enabled,
      isRunning: shouldRun,
      anchorEpochMs: now.epochMs,
      anchorMonotonicMs: now.monotonicMs,
      clearMonotonic: now.monotonicMs == null,
      bootId: now.bootId,
    );
    _timers[index] = timer;
    return timers;
  }

  /// Aligns every enabled timer with the main timer's running state.
  List<ConcurrentTimer> syncWithMain(bool mainRunning) {
    final now = clock.read();
    for (var i = 0; i < _timers.length; i++) {
      final timer = _timers[i];
      final shouldRun = timer.enabled && mainRunning;
      if (timer.isRunning == shouldRun) continue;
      var next = settleConcurrentTimer(timer, now);
      next = next.copyWith(
        isRunning: shouldRun,
        anchorEpochMs: now.epochMs,
        anchorMonotonicMs: now.monotonicMs,
        clearMonotonic: now.monotonicMs == null,
        bootId: now.bootId,
      );
      _timers[i] = next;
    }
    return timers;
  }

  List<ConcurrentTimer> start(String id) {
    final now = clock.read();
    final index = _indexOf(id);
    var timer = settleConcurrentTimer(_timers[index], now);
    if (timer.isRunning) return timers;
    timer = timer.copyWith(
      isRunning: true,
      anchorEpochMs: now.epochMs,
      anchorMonotonicMs: now.monotonicMs,
      clearMonotonic: now.monotonicMs == null,
      bootId: now.bootId,
    );
    _timers[index] = timer;
    return timers;
  }

  List<ConcurrentTimer> pause(String id) {
    final now = clock.read();
    final index = _indexOf(id);
    var timer = settleConcurrentTimer(_timers[index], now);
    if (!timer.isRunning) return timers;
    timer = timer.copyWith(isRunning: false);
    _timers[index] = timer;
    return timers;
  }

  List<ConcurrentTimer> reset(String id, {bool mainRunning = false}) {
    final now = clock.read();
    final index = _indexOf(id);
    final current = _timers[index];
    final timer = current.copyWith(
      elapsedMs: 0,
      isRunning: current.enabled && mainRunning,
      anchorEpochMs: now.epochMs,
      anchorMonotonicMs: now.monotonicMs,
      clearMonotonic: now.monotonicMs == null,
      bootId: now.bootId,
    );
    _timers[index] = timer;
    return timers;
  }

  List<ConcurrentTimer> delete(String id) {
    _timers.removeAt(_indexOf(id));
    return timers;
  }
}
