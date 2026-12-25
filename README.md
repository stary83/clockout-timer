# Clockout Timer

An offline-first, personal clock-out-time balance timer for Android (with a
reasonably portable Flutter/Dart core for iOS and other platforms). No account,
no sync, no analytics, no ads, and no network calls.

See [TIMER_RULES.md](TIMER_RULES.md) for the complete integer timer rules and
architecture specification.

## Behaviour

- The balance is stored as a signed **integer** duration (milliseconds) at a
  timestamp anchor; the multiplier is an integer micro-multiplier. Balance is
  always derived from `(anchor, elapsed real time, multiplier)` — never by
  subtracting one second in a loop.
- A positive balance counts down toward zero and **keeps counting below zero**
  into negative time (`−00:12:34`) without stopping or clamping.
- Add/subtract time with presets (`+5`, `+15`, `+30`, `+1 hr` and their negative
  counterparts) or a custom minutes/seconds input, while paused or running.
- Rate presets: `0.5×`, `1×`, `2×`, `4×`, plus validated custom rates
  (`0.1×`–`10×`, max 3 decimals). At `2×`, the balance changes by 2
  balance-seconds per real second; at `0.5×`, by 1 balance-second per 2 real
  seconds. The same rate governs how quickly a negative balance grows.
- Changing the multiplier or balance during a run **first settles elapsed time
  with the old settings**, then applies the new ones.
- **Reset** sets the balance to `00:00:00`, pauses the timer, and re-arms the
  zero-crossing alert. It always asks for confirmation.
- A one-time zero-crossing alert fires when passing from positive through zero
  into negative time (sound and vibration independently configurable). It
  re-arms only when the balance becomes positive again.

## Android implementation and permissions

Official Android documentation was consulted for foreground services,
notification runtime permission, action-button limits and alarm scheduling:

- [Foreground services](https://developer.android.com/develop/background-work/services/fgs)
- [Foreground service types](https://developer.android.com/develop/background-work/services/fgs/service-types)
- [Background FGS start restrictions](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start)
- [Notifications / actions](https://developer.android.com/develop/ui/compose/notifications/create-notification)
- [Notification runtime permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission)
- [Alarms](https://developer.android.com/training/scheduling/alarms)
- [Android 15 FGS boot restrictions](https://developer.android.com/about/versions/15/behavior-changes-15#fgs-boot-completed)

**Why native Kotlin rather than a notification plugin:** Android limits a
notification to **3 action buttons** (Pause/Resume, `+5 min`, `−5 min`), and
notification actions must update persisted state even when the Dart isolate is
not running. `flutter_local_notifications` can spawn a background Dart isolate
for actions, but that starts a second Flutter engine for each action. A small
native Kotlin layer (foreground service + broadcast receiver + SharedPreferences
store) handles actions, restoration and the zero-crossing alarm directly with
minimal permissions and no extra Android plugin dependency.

| Permission | Why | Requested when |
| --- | --- | --- |
| `POST_NOTIFICATIONS` (Android 13+) | Ongoing notification + zero-crossing alert | Only when the user taps Start or enables notifications |
| `FOREGROUND_SERVICE` | Required to host the ongoing notification | Manifest (normal, auto-granted) |
| `FOREGROUND_SERVICE_SPECIAL_USE` (Android 14+) | Required for the `specialUse` FGS type | Manifest (normal, auto-granted) |
| `RECEIVE_BOOT_COMPLETED` | Restore running timer, notification and alarm after reboot | Manifest (normal, auto-granted) |

No exact-alarm permission (`SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM`), no wake
lock, no battery-optimization exemption, and no network permission are
requested. The zero-crossing alert uses an **inexact**
`AlarmManager.setAndAllowWhileIdle` alarm; the foreground service hosts the
ongoing notification without polling or a per-second wake-up. While the app is
in the foreground, its normal 1-second UI tick also refreshes the notification
and detects zero crossings.

Android 14+ requires a `specialUse` foreground service type to be declared in
the Google Play Console when publishing this app.

### Dependencies

- `material_ui ^1.1.0` — the Flutter SDK's Material 3 library in Flutter 3.50
  (`package:flutter/material.dart` is deprecated in favour of it).
- `shared_preferences ^2.5.6` — local-only persistence on non-Android platforms
  (maintained, published Oct 2026, compatible with Flutter 3.41+ / Dart 3.11+).
- `flutter_local_notifications ^23.2.0` — iOS local zero-crossing alert only
  (verified publisher, published Dec 2026, compatible with Flutter 3.44+ /
  Dart 3.12+). Android does not use any notification plugin.

## Platform limitations

- **Android Doze / battery saver:** the inexact zero-crossing alarm can be
  delayed until the device exits Doze; the balance is always recomputed from
  persisted anchors when it fires, when an action is used, or when the app
  opens. Some OEMs (Xiaomi, Huawei, Samsung, etc.) restrict background work and
  may delay alarms or stop services; users may need to allow background activity
  for the app in device settings.
- **Android FGS restart after process kill:** `START_STICKY` asks the system to
  restart the service, but the OS may not do so on every device/version. If the
  FGS cannot be restarted from the background, a regular ongoing notification
  is shown instead; toggling Pause/Resume still works via the receiver, and
  opening the app restores the exact balance.
- **Clock changes:** within a single boot, Android uses
  `SystemClock.elapsedRealtime()` so manual or NTP wall-clock changes do not
  affect the running balance. Across a device restart, `elapsedRealtime` resets
  and wall-clock time must be used; user-initiated or NTP clock changes while
  the device is off cannot be detected and can skew the restored balance.
- **Notification permission denied:** the timer still works in-app, but
  ongoing notifications, quick actions and the zero-crossing alert are
  unavailable. The UI explains this and offers a shortcut to system settings.
- **iOS (portability, not parity):** iOS has no foreground-service equivalent
  for an undismissable ongoing notification, and iOS does not guarantee that
  notification action buttons execute app code after termination. The iOS
  implementation uses the same pure Dart timer engine and local
  SharedPreferences restoration, with a local zero-crossing alert via
  `flutter_local_notifications`; controls while the app is closed are not
  equivalent to Android.

## Manual real-device test steps (notification & restoration)

Automated unit/widget tests cover timer math, persistence, channel mapping and
UI. Notification delivery and process-kill behaviour must be verified on a real
device (or an Android emulator with Google APIs):

1. Install a debug build: `flutter run --release` or `flutter build apk --debug`.
2. **Foreground:** tap Start; confirm the ongoing notification shows the
   current balance and rate (`1×`), with Pause, `+5 min`, `−5 min` buttons.
   Verify notification actions update the in-app balance immediately.
3. **Background:** press Home; from the notification drawer use Pause/Resume,
   `+5 min`, `−5 min`. Reopen the app and verify the exact balance matches.
4. **Process termination:** with the timer running, swipe the app away from
   Recents (or `adb shell am force-stop com.example.clockout_timer`), then use
   notification actions. Reopen the app and verify the balance reflects both
   elapsed time and actions.
5. **Zero crossing:** set `+10 seconds` (Custom add), select `2×`, start, and
   lock the screen / background the app. Confirm a separate one-time
   "Clock-out time reached" alert after ~5 real seconds, no repeated alerts
   while negative, and the ongoing notification still present showing negative
   time.
6. **Permission denial:** revoke `POST_NOTIFICATIONS` in system settings,
   restart the app, confirm the in-app warning, and verify Start/Pause/Reset and
   custom multipliers still work.
7. **Reboot:** with the timer running, reboot the device; verify balance after
   the offline period, restored notification and rescheduled zero alarm.
8. **Android version checks:** repeat steps 3–5 on Android 13 (runtime
   permission), Android 14 (FGS `specialUse`), and Android 15+ (boot FGS
   restrictions); note any OEM-specific delays.
