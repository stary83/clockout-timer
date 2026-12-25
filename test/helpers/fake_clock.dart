import 'package:clockout_timer/domain/clock.dart';

/// Deterministic clock for tests. Time only moves when [advance] is called.
class FakeClock implements TimerClock {
  FakeClock({
    this.epochMs = 1000000000000,
    this.monotonicMs = 0,
    this.bootId = 'boot-1',
  });

  int epochMs;
  int monotonicMs;
  String? bootId;

  @override
  ClockReading read() => ClockReading(
        epochMs: epochMs,
        monotonicMs: monotonicMs,
        bootId: bootId,
      );

  void advance(Duration duration) {
    final ms = duration.inMilliseconds;
    epochMs += ms;
    monotonicMs += ms;
  }

  /// Simulates a device restart: elapsedRealtime resets, wall clock moves on.
  void reboot({Duration downtime = Duration.zero}) {
    bootId = 'boot-${(int.parse(bootId!.split('-').last) + 1)}';
    monotonicMs = 0;
    epochMs += downtime.inMilliseconds;
  }

  /// Simulates the user or NTP changing the wall clock while monotonic time
  /// continues normally (defensive clock-change testing).
  void setWallClockDelta(int deltaMs) {
    epochMs += deltaMs;
  }
}
