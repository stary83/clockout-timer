import 'clock.dart';
import 'timer_math.dart';

/// The complete persisted timer state. All fields are integers or booleans;
/// [balanceMs] and [multiplierMicros] are never floating point.
class TimerSnapshot {
 const TimerSnapshot({
    required this.balanceMs,
    required this.anchorEpochMs,
    this.anchorMonotonicMs,
    this.bootId,
    required this.isRunning,
    required this.multiplierMicros,
    required this.zeroAlertArmed,
    this.alertSoundEnabled = true,
    this.alertVibrationEnabled = true,
  });

  factory TimerSnapshot.initial() => TimerSnapshot(
        balanceMs: 0,
        anchorEpochMs: 0,
        isRunning: false,
        multiplierMicros: multiplierScale,
        zeroAlertArmed: true,
      );

  factory TimerSnapshot.fromJson(Map<String, dynamic> json) => TimerSnapshot(
        balanceMs: (json['balanceMs'] as num).toInt(),
        anchorEpochMs: (json['anchorEpochMs'] as num).toInt(),
        anchorMonotonicMs: (json['anchorMonotonicMs'] as num?)?.toInt(),
        bootId: json['bootId'] as String?,
        isRunning: json['isRunning'] as bool? ?? false,
        multiplierMicros: (json['multiplierMicros'] as num?)?.toInt() ??
            multiplierScale,
        zeroAlertArmed: json['zeroAlertArmed'] as bool? ?? true,
        alertSoundEnabled: json['alertSoundEnabled'] as bool? ?? true,
        alertVibrationEnabled: json['alertVibrationEnabled'] as bool? ?? true,
      );

  final int balanceMs;
  final int anchorEpochMs;
  final int? anchorMonotonicMs;
  final String? bootId;
  final bool isRunning;
  final int multiplierMicros;
  final bool zeroAlertArmed;
  final bool alertSoundEnabled;
  final bool alertVibrationEnabled;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'balanceMs': balanceMs,
        'anchorEpochMs': anchorEpochMs,
        'anchorMonotonicMs': anchorMonotonicMs,
        'bootId': bootId,
        'isRunning': isRunning,
        'multiplierMicros': multiplierMicros,
        'zeroAlertArmed': zeroAlertArmed,
        'alertSoundEnabled': alertSoundEnabled,
        'alertVibrationEnabled': alertVibrationEnabled,
      };

  bool get isNegative => balanceMs < 0;

  TimerSnapshot copyWith({
    int? balanceMs,
    int? anchorEpochMs,
    int? anchorMonotonicMs,
    bool clearMonotonic = false,
    String? bootId,
    bool? isRunning,
    int? multiplierMicros,
    bool? zeroAlertArmed,
    bool? alertSoundEnabled,
    bool? alertVibrationEnabled,
  }) =>
      TimerSnapshot(
        balanceMs: balanceMs ?? this.balanceMs,
        anchorEpochMs: anchorEpochMs ?? this.anchorEpochMs,
        anchorMonotonicMs: clearMonotonic ? null : (anchorMonotonicMs ?? this.anchorMonotonicMs),
        bootId: bootId ?? this.bootId,
        isRunning: isRunning ?? this.isRunning,
        multiplierMicros: multiplierMicros ?? this.multiplierMicros,
        zeroAlertArmed: zeroAlertArmed ?? this.zeroAlertArmed,
        alertSoundEnabled: alertSoundEnabled ?? this.alertSoundEnabled,
        alertVibrationEnabled: alertVibrationEnabled ?? this.alertVibrationEnabled,
      );

  @override
  bool operator ==(Object other) =>
      other is TimerSnapshot &&
      other.balanceMs == balanceMs &&
      other.anchorEpochMs == anchorEpochMs &&
      other.anchorMonotonicMs == anchorMonotonicMs &&
      other.bootId == bootId &&
      other.isRunning == isRunning &&
      other.multiplierMicros == multiplierMicros &&
      other.zeroAlertArmed == zeroAlertArmed &&
      other.alertSoundEnabled == alertSoundEnabled &&
      other.alertVibrationEnabled == alertVibrationEnabled;

  @override
  int get hashCode => Object.hash(
        balanceMs,
        anchorEpochMs,
        anchorMonotonicMs,
        bootId,
        isRunning,
        multiplierMicros,
        zeroAlertArmed,
        alertSoundEnabled,
        alertVibrationEnabled,
      );

  @override
  String toString() => 'TimerSnapshot($toJson)';
}

/// Snapshot plus the derived balance at a specific clock reading and whether a
/// zero-crossing alert was triggered by this operation.
class TimerStateView {
  const TimerStateView({
    required this.snapshot,
    required this.balanceMs,
    required this.now,
    this.zeroCrossingAlert = false,
  });

  final TimerSnapshot snapshot;
  final int balanceMs;
  final ClockReading now;
  final bool zeroCrossingAlert;

  bool get isRunning => snapshot.isRunning;
  int get multiplierMicros => snapshot.multiplierMicros;
  String get formattedBalance => formatBalanceMs(balanceMs);
  String get formattedMultiplier => formatMultiplier(multiplierMicros);
}

/// Result of a state transition in the pure [TimerEngine].
class TimerTransition {
  const TimerTransition(this.snapshot, {this.zeroCrossingAlert = false});

  final TimerSnapshot snapshot;
  final bool zeroCrossingAlert;
}

int _clampInt64(int value) {
  const max = maxInt64 - 1000;
  const min = -maxInt64 + 1000;
  if (value > max) return max;
  if (value < min) return min;
  return value;
}

/// Elapsed real milliseconds since the anchor, using the monotonic clock when
/// the anchor and current reading belong to the same boot, and wall clock
/// otherwise. Backward jumps are treated as zero elapsed time.
int elapsedRealMs(TimerSnapshot snapshot, ClockReading now) {
  if (!snapshot.isRunning) return 0;
  final sameBoot = snapshot.bootId != null &&
      now.bootId != null &&
      snapshot.bootId == now.bootId;
  if (sameBoot &&
      snapshot.anchorMonotonicMs != null &&
      now.monotonicMs != null) {
    final delta = now.monotonicMs! - snapshot.anchorMonotonicMs!;
    return delta > 0 ? delta : 0;
  }
  final delta = now.epochMs - snapshot.anchorEpochMs;
  return delta > 0 ? delta : 0;
}

/// Balance at [now], derived from the anchor and elapsed time in one integer
/// calculation (no per-second loop).
int computeBalanceMs(TimerSnapshot snapshot, ClockReading now) {
  if (!snapshot.isRunning) return snapshot.balanceMs;
  final elapsed = elapsedRealMs(snapshot, now);
  final delta = elapsedBalanceMs(elapsed, snapshot.multiplierMicros);
  return _clampInt64(snapshot.balanceMs - delta);
}

/// Settles elapsed time with the *current* settings and re-anchors at [now].
TimerSnapshot settle(TimerSnapshot snapshot, ClockReading now) {
  if (!snapshot.isRunning) return snapshot;
  return snapshot.copyWith(
    balanceMs: computeBalanceMs(snapshot, now),
    anchorEpochMs: now.epochMs,
    anchorMonotonicMs: now.monotonicMs,
    clearMonotonic: now.monotonicMs == null,
    bootId: now.bootId,
  );
}

/// Pure state machine for timer transitions. Mutations always settle elapsed
/// time using the old multiplier before applying new settings.
class TimerEngine {
  TimerEngine({
    required this.clock,
    TimerSnapshot? snapshot,
  }) : _snapshot = snapshot ?? TimerSnapshot.initial();

  final TimerClock clock;
  TimerSnapshot _snapshot;

  TimerSnapshot get snapshot => _snapshot;

  TimerStateView view([
    ClockReading? reading,
    bool zeroCrossingAlert = false,
  ]) {
    final now = reading ?? clock.read();
    return TimerStateView(
      snapshot: _snapshot,
      balanceMs: computeBalanceMs(_snapshot, now),
      now: now,
      zeroCrossingAlert: zeroCrossingAlert,
    );
  }

  /// Applies a state change, settling first with the old multiplier.
  TimerStateView _mutate(
    TimerTransition Function(TimerSnapshot settled, ClockReading now) change,
  ) {
    final now = clock.read();
    final settled = settle(_snapshot, now);
    final result = change(settled, now);
    _snapshot = result.snapshot;
    return view(now, result.zeroCrossingAlert);
  }

  TimerStateView start() => _mutate((settled, now) {
        if (settled.isRunning) {
          return TimerTransition(settled);
        }
        return TimerTransition(
          settled.copyWith(
            isRunning: true,
            anchorEpochMs: now.epochMs,
            anchorMonotonicMs: now.monotonicMs,
            clearMonotonic: now.monotonicMs == null,
            bootId: now.bootId,
          ),
        );
      });

  TimerStateView pause() => _mutate((settled, now) {
        if (!settled.isRunning) return TimerTransition(settled);
        return TimerTransition(settled.copyWith(isRunning: false));
      });

  TimerStateView reset() => _mutate((settled, now) => TimerTransition(
        settled.copyWith(
          balanceMs: 0,
          isRunning: false,
          anchorEpochMs: now.epochMs,
          anchorMonotonicMs: now.monotonicMs,
          clearMonotonic: now.monotonicMs == null,
          bootId: now.bootId,
          zeroAlertArmed: true,
        ),
      ));

  /// Adds a positive [deltaMs] or subtracts when negative.
  TimerStateView adjust(int deltaMs) => _mutate((settled, now) {
        final nextBalance = _clampInt64(settled.balanceMs + deltaMs);
        final crossed = settled.zeroAlertArmed &&
            settled.isRunning &&
            settled.balanceMs > 0 &&
            nextBalance <= 0;
        return TimerTransition(
          settled.copyWith(
            balanceMs: nextBalance,
            anchorEpochMs: now.epochMs,
            anchorMonotonicMs: now.monotonicMs,
            clearMonotonic: now.monotonicMs == null,
            bootId: now.bootId,
            zeroAlertArmed: crossed ? false : (nextBalance > 0 || settled.zeroAlertArmed),
          ),
          zeroCrossingAlert: crossed,
        );
      });

  TimerStateView setMultiplier(int multiplierMicros) {
    if (!isValidMultiplierMicros(multiplierMicros)) {
      throw ArgumentError.value(
          multiplierMicros, 'multiplierMicros', 'Multiplier out of allowed range');
    }
    return _mutate((settled, now) => TimerTransition(
          settled.copyWith(
            multiplierMicros: multiplierMicros,
            anchorEpochMs: now.epochMs,
            anchorMonotonicMs: now.monotonicMs,
            clearMonotonic: now.monotonicMs == null,
            bootId: now.bootId,
          ),
        ));
  }

  TimerStateView setAlertOptions({bool? sound, bool? vibration}) {
    _snapshot = _snapshot.copyWith(
      alertSoundEnabled: sound ?? _snapshot.alertSoundEnabled,
      alertVibrationEnabled: vibration ?? _snapshot.alertVibrationEnabled,
    );
    return view();
  }

  /// Recomputes the current balance; signals a zero crossing at most once per
  /// positive-to-negative cycle and disarms the alert flag.
  TimerStateView refresh() {
    final now = clock.read();
    final current = computeBalanceMs(_snapshot, now);
    final crossed = _snapshot.isRunning &&
        _snapshot.zeroAlertArmed &&
        _snapshot.balanceMs > 0 &&
        current <= 0;
    if (crossed) {
      _snapshot = _snapshot.copyWith(zeroAlertArmed: false);
    }
    return view(now, crossed);
  }
}
