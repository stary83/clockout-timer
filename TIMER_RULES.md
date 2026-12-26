# Clockout Timer — rules and architecture

## Core model (integer-only)

- The main timer value is stored as a **signed integer number of milliseconds** (`balanceMs`) at a
  specific anchor instant. There is no floating-point countdown.
- The rate is stored as an **integer micro-multiplier** (`multiplierMicros`, e.g. `1x = 1_000_000`,
  `0.5x = 500_000`, `2x = 2_000_000`, `4x = 4_000_000`).
- The direction is stored as `mode`: `countdown` (default) or `countup`.
- Elapsed balance milliseconds = `(elapsedRealMs * multiplierMicros) ~/ 1_000_000`
  (integer division, truncating toward zero). Performed in 64-bit integer arithmetic in both
  Dart (`int`) and Kotlin (`Long`).
- Current value while running: `balanceMs - elapsedBalanceMs` in `countdown`,
  `balanceMs + elapsedBalanceMs` in `countup`.
- In `countdown`, a positive value counts down toward zero and **continues below zero** without
  stopping or clamping. Negative balances become more negative at the selected rate.
- In `countup`, the value increases at the selected rate from zero or from any preserved value.
- Switching mode keeps the running state. A running timer settles elapsed time with the old
  mode and continues in the new direction from the same value and instant.
- Adding time increases the value (`balanceMs + deltaMs`), subtracting decreases it
  (`balanceMs - deltaMs`) in both modes. Example: −10 min + 15 min = +5 min.
- Display: `HH:MM:SS` (hours not capped), magnitude rounded up to whole seconds
  (`(absMs + 999) ~/ 1000`), so `00:00` is shown only at exactly zero and `−00:00` never appears.
  Negative values are prefixed with U+2212 `−` and styled with the theme's error color.

## Anchors and timekeeping

A persisted snapshot contains:

| Field | Meaning |
| --- | --- |
| `balanceMs` | Signed balance at the anchor instant |
| `anchorEpochMs` | Wall-clock milliseconds since Unix epoch at the anchor |
| `anchorMonotonicMs` | Monotonic milliseconds since boot at the anchor (Android; `null` elsewhere) |
| `bootId` | Android boot identifier (`SystemProperties` / `Settings.Secure` boot counter); distinguishes reboots |
| `isRunning` | Whether the timer is counting |
| `multiplierMicros` | Integer rate multiplier |
| `mode` | `countdown` or `countup` (missing values default to `countdown`) |
| `zeroAlertArmed` | `true` until a positive→negative crossing fires the alert once |
| `alertSoundEnabled`, `alertVibrationEnabled` | User-controlled alert behaviour |

- Elapsed real time is derived from the difference between the current clock and the anchors —
  **never** by subtracting one second per tick.
- Android: if `bootId` matches, use `SystemClock.elapsedRealtime()` (monotonic, immune to wall-clock
  changes while booted). If the boot changed (device restart), fall back to wall clock
  (`System.currentTimeMillis()`), because elapsedRealtime resets on boot.
- A negative or implausible monotonic delta is clamped to zero; a backward jump in wall clock
  relative to the anchor yields zero elapsed time.
- Remaining limitation: wall-clock adjustments/NTP corrections while the device is off or while no
  monotonic clock is available can skew the balance across a restart. This is inherent to
  wall-clock persistence and is documented in the README.

## State transitions

Every mutation while running **first settles** the elapsed time using the *old* multiplier and
re-anchors at `now`, then applies the new value. A new multiplier is never applied retroactively.

- `start` / `resume`: settle, set `isRunning = true`, re-anchor.
- `pause`: settle, set `isRunning = false`, re-anchor.
- `reset`: balance = `0`, `isRunning = false`, re-anchor, `zeroAlertArmed = true`.
  Destructive; UI requires confirmation.
- `adjust(+deltaMs / −deltaMs)`: settle, add delta, re-anchor; if new balance > 0, arm alert;
  if previously armed, running, and new balance ≤ 0, signal one zero-crossing alert.
- `setMultiplier`: validate, settle with old multiplier, set new multiplier, re-anchor.
- `setMode(mode)`: no-op if already in that mode. Otherwise settle elapsed time with the
  old mode, preserve the numeric value, keep the running state (`isRunning` is unchanged),
  re-anchor at now, and re-arm the zero alert if the value is positive. Never discards the
  value and never stops a running timer.
- `tick(now)`: read-only derived value; if running, armed, in `countdown` mode, and value
  ≤ 0, emit one zero-crossing alert and disarm (persisted). `countup` never fires it.
- `reset`: sets the value to 0, pauses, re-anchors, re-arms the alert; preserves mode,
  multiplier and alert options; does not touch concurrent timers or presets.

## Concurrent timers

- Stored as a list of independent snapshots: `id`, `name`, `elapsedMs`, `anchorEpochMs`,
  `anchorMonotonicMs`, `bootId`, `isRunning`, `enabled`.
- Elapsed time while running: `elapsedMs + elapsedRealMs(anchor, now)`, always at exactly
  **1×**. There is no multiplier and no link to the main timer's mode or multiplier.
- `enabled` is the On/Off switch shown in the app and in the Android notification. An
  enabled timer runs while the main timer runs (`isRunning = enabled && mainRunning`).
  Changing the main timer's running state syncs every enabled timer on Dart and Android.
  Changing the main timer's mode does not stop the main timer, so enabled concurrent timers
  keep running.
- `setEnabled(id, enabled, mainRunning)`: settle, update `enabled`, set running to
  `enabled && mainRunning`, re-anchor at now.
- `syncWithMain(mainRunning)`: align every timer's running state with `enabled &&
  mainRunning`, settling first when the state changes.
- `reset`: value 0, running if `enabled && mainRunning`, anchor at now. `delete`: remove
  only that timer.
- `update(id, name, elapsedMs)`: settle at now, apply non-empty name and/or non-negative
  elapsed value, re-anchor, keep running state. Other timers are unchanged.
- The internal `start`/`pause` operations still exist for direct control and tests, but the
  app UI and notification use the On/Off switch.
- Persisted in `SharedPreferences` (`clockout_timer.concurrent.v1`) on every platform;
  restoration uses the same anchor math. No background loop and no per-timer notification.

## Alert semantics

- The zero-crossing alert is a **separate** notification (own Android channel) from the ongoing
  timer notification. It fires **once** in `countdown` mode when transitioning from > 0 to
  ≤ 0 while armed. It never fires in `countup` mode.
- It re-arms only when the balance becomes positive again (e.g. adding time).
- Sound and vibration are independently user-controllable; OS Do Not Disturb and user channel
  settings still take precedence.
- The ongoing timer notification remains available and keeps counting below zero.

## Android architecture

```
Dart UI  ──MethodChannel──>  MainActivity / TimerBridge (Kotlin)
                                     │
                                     v
                         TimerStore (SharedPreferences, single writer)
                                     │
                 ┌───────────────────┼────────────────────┐
                 v                   v                    v
    TimerForegroundService   TimerActionReceiver    AlarmManager (inexact)
    (ongoing notification)   (actions + boot +       (zero crossing)
                              zero alarm + time set)
```

- `TimerStore` is the single writer on Android. All mutations (UI channel calls and notification
  actions) go through it, so the persisted state is identical whether changed from the app or
  from a notification action with the process dead.
- `TimerForegroundService` (`foregroundServiceType="specialUse"`) hosts the ongoing notification
  while running; it performs **no loop, no polling, no wake lock**.
- While running: `setOngoing(true)`, `setOnlyAlertOnce(true)`, `IMPORTANCE_LOW` channel,
  custom layout (`notification_timer.xml`) with a large timer value, mode
  (`Countdown`/`Count-up`), state and multiplier, a **Concurrent timers** section with up to
  5 rows and an On/Off button per row (writing the Dart-owned
  `FlutterSharedPreferences` key `flutter.clockout_timer.concurrent.v1`), and one
  Pause/Resume action. Tap opens the app. Mode changes happen in the app UI via `setMode`;
  notification actions update the same `TimerStore` snapshot. The old `+5 min` and
  `−5 min` notification actions are removed.
- While paused: a cancellable paused notification with the same custom layout, the
  Resume action and concurrent On/Off buttons when permission allows.
- `ConcurrentStore` mirrors `ConcurrentTimersEngine` on Android: `syncWithMain` follows the
  main timer's running state, and `toggle` flips one timer's `enabled` flag. The Dart
  controller reloads the concurrent list when the app resumes to pick up notification
  changes.
- Zero-crossing alarm: scheduled only for a running, armed `countdown` timer with a positive
  value, using `setAndAllowWhileIdle` at `now + ceil(balanceMs * 1e6 / multiplierMicros)`;
  recalculated on every pause/resume/adjust/multiplier/mode/boot/time-change.
- Notification display refreshes on app open, on every action, at the zero alarm, and from the
  foreground UI's 1-second tick (while the app is already awake) — no once-per-second background work.
- Permissions: `POST_NOTIFICATIONS` (runtime, Android 13+, requested only when needed),
  `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE` (API 34+), `RECEIVE_BOOT_COMPLETED`.
  No exact-alarm permission, no wake lock, no network permission.
- Android 14+ `specialUse` requires a Play Console declaration when publishing.

## Non-Android (portability)

The same pure Dart domain model is used everywhere. On non-Android platforms a Dart
`LocalTimerRepository` stores the same JSON snapshot in `shared_preferences`, a 1-second UI tick
handles zero-crossing detection, and `flutter_local_notifications` supplies the closest supported
local alert. iOS has no foreground-service ongoing notification or guaranteed background action
handling after termination; this difference is documented, not claimed to be equivalent.
