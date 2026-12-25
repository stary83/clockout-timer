/// A single, consistent reading of the clocks used for timer calculations.
///
/// [epochMs] is wall-clock time since the Unix epoch and is the only clock
/// available on every platform and across device restarts. [monotonicMs] is a
/// monotonic elapsed time (Android `SystemClock.elapsedRealtime()`) that is
/// immune to wall-clock changes within a single boot. [bootId] identifies the
/// current boot so a stale monotonic anchor is never used after a restart.
class ClockReading {
  const ClockReading({
    required this.epochMs,
    this.monotonicMs,
    this.bootId,
  });

  final int epochMs;
  final int? monotonicMs;
  final String? bootId;

  @override
  String toString() => 'ClockReading(epochMs: $epochMs, '
      'monotonicMs: $monotonicMs, bootId: $bootId)';
}

/// Testable clock abstraction: production code reads real clocks, tests use a
/// [FakeClock] and advance time deterministically.
abstract class TimerClock {
  ClockReading read();
}

/// Default clock for platforms without a native clock bridge.
class SystemTimerClock implements TimerClock {
  const SystemTimerClock();

  @override
  ClockReading read() =>
      ClockReading(epochMs: DateTime.now().millisecondsSinceEpoch);
}
