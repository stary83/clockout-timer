# Clockout Timer — rules and architecture

## Core model (integer-only)

- The balance is stored as a **signed integer number of milliseconds** (`balanceMs`) at a
  specific anchor instant. There is no floating-point countdown.
- The rate is stored as an **integer micro-multiplier** (`multiplierMicros`, e.g. `1x = 1_000_000`,
  `0.5x = 500_000`, `2x = 2_000_000`, `4x = 4_000_000`).
- Elapsed balance milliseconds = `(elapsedRealMs * multiplierMicros) ~/ 1_000_000`
  (integer division, truncating toward zero). Performed in 64-bit integer arithmetic in both
  Dart (`int`) and Kotlin (`Long`).
- Current balance while running: `balanceMs - elapsedBalanceMs`.
- Positive balance counts down toward zero and **continues below zero** without stopping or clamping.
- Negative balance becomes more negative at the same selected rate.
- Adding time increases the balance (`balanceMs + deltaMs`), subtracting decreases it
  (`balanceMs - deltaMs`). Example: −10 min + 15 min = +5 min.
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
- `tick(now)`: read-only derived balance; if running, armed, and balance ≤ 0, emit one
  zero-crossing alert and disarm (persisted).

## Alert semantics

- The zero-crossing alert is a **separate** notification (own Android channel) from the ongoing
  timer notification. It fires **once** when transitioning from > 0 to ≤ 0 while armed.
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
  content = current balance + multiplier, actions = Pause/Resume, +5 min, −5 min, tap opens app.
- While paused: a cancellable paused notification with Resume/+5/−5 actions when permission allows.
- Zero-crossing alarm: `setAndAllowWhileIdle` at `anchorEpochMs + ceil(balanceMs * 1e6 / multiplierMicros)`;
  recalculated on every pause/resume/adjust/multiplier/boot/time-change.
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
