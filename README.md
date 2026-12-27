### Ai use

This project was fully created with AI.

# Clockout Timer

An offline-first, personal clock-out-time balance timer for Android (with a
reasonably portable Flutter/Dart core for iOS and other platforms). No account,
no sync, no analytics, no ads, and no network calls.

See [TIMER_RULES.md](TIMER_RULES.md) for the complete integer timer rules and
architecture specification, [docs/building.md](docs/building.md) for manual
build steps, [docs/theming.md](docs/theming.md) for the theme system and
[docs/notifications.md](docs/notifications.md) for the native notification
details.

## Behaviour

- The main timer value is stored as a signed **integer** duration (milliseconds)
  at a timestamp anchor; the multiplier is an integer micro-multiplier. The
  value is always derived from `(anchor, elapsed real time, multiplier, mode)`
  — never by subtracting or adding one second in a loop.
- **Countdown** (default): a positive value counts down toward zero and **keeps
  counting below zero** into negative time (`−00:12:34`) without stopping or
  clamping.
- **Count-up**: the value increases while running (`00:00:00` → positive, or
  from any preserved value). The selected multiplier applies to increases.
- The mode selector uses chip highlighting only; it has no dialog and no
  snackbar. **Switching mode first settles elapsed time with the old mode,
  preserves the current value, and keeps the timer running in the new
  direction.** The direction change is shown on screen
  (`Countdown`/`Count-up`). Selecting the current mode does nothing. Reset is
  the explicit way to return to zero.
- Add/subtract time with presets (`+5`, `+15`, `+30`, `+1 hr` and their negative
  counterparts) or a custom minutes/seconds input, while paused or running.
  Custom presets support Add or Set, reordering, editing, deleting and local
  persistence; a Set preset sets the value to exactly that duration.
- Rate presets: `0.5×`, `1×`, `2×`, `4×`, plus validated custom rates
  (`0.1×`–`10×`, max 3 decimals) in both modes. At `2×`, the value changes by 2
  seconds per real second; at `0.5×`, by 1 second per 2 real seconds. In
  countdown this reduces the value; in count-up it increases it.
- Changing the multiplier, mode, add/subtract amount, or applying a preset
  during a run **first settles elapsed time with the old settings**, then
  applies the new ones.
- **Reset** (main timer) sets the value to `00:00:00`, pauses the timer,
  preserves the selected mode and multiplier, and re-arms the zero-crossing
  alert. It always asks for confirmation and does not change concurrent timers
  or presets.
- A one-time zero-crossing alert fires in **Countdown mode only** when passing
  from positive through zero into negative time (sound and vibration
  independently configurable). It re-arms when the value becomes positive
  again. Count-up mode never fires this alert, including when the value passes
  zero manually or while running.
- Appearance has three local settings: mode (System / Light / Dark), one of
  seven color palettes (Teal default, Indigo, Ember, Rose, Violet, Forest,
  Slate) and design style (Rounded default, Crisp). Each palette has tuned
  light and dark colors and a live preview in Settings → Appearance. Changes
  apply immediately and persist; see [docs/theming.md](docs/theming.md).

## Concurrent timers

- Add any number of named concurrent timers from the **Concurrent timers**
  panel on the main screen. There is no fixed limit beyond device storage;
  the list scrolls with the page and does not replace the main timer display.
- Each timer counts elapsed real time **upward at exactly 1×**. It has no
  multiplier and never inherits the main timer's mode or multiplier.
- Each timer has an **On/Off switch**. When it is on, the timer starts and
  stops with the main timer and counts upward at 1× while the main timer runs.
  When it is off, the timer stays paused at its current value. Changing the
  main timer mode does not stop the main timer, so enabled concurrent timers
  keep running too.
- Each timer also has a **Reset** icon (confirmed), a **pencil** icon to rename
  it and edit elapsed time (one dialog for name, hours, minutes and seconds),
  and a **trash** icon to delete it (confirmed). Editing to zero is blocked in
  the edit dialog; Reset is the explicit confirmed way to clear accumulated
  time.
- Changing one timer's switch, name, time, reset state or deletion never
  changes the main timer or any other concurrent timer.
- Each timer's identifier, name, accumulated duration, switch state, running
  state and time anchors are stored locally (`SharedPreferences`). Restoration
  after backgrounding, process termination or restart derives elapsed time
  from the anchors, not a background loop. The Android ongoing notification
  lists up to 5 concurrent timers and has an On/Off button for each one that
  updates the same stored list.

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
notification to **3 action buttons**, and notification actions must update
persisted state even when the Dart isolate is not running.
`flutter_local_notifications` can spawn a background Dart isolate for actions,
but that starts a second Flutter engine for each action. A small native Kotlin
layer (foreground service + broadcast receiver + SharedPreferences store)
handles actions, the custom notification layout, restoration and the
zero-crossing alarm directly with minimal permissions and no extra Android
plugin dependency.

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
and detects zero crossings. The ongoing notification uses separate collapsed
and expanded custom layouts: a single-line auto-sizing timer value, mode
(`Countdown`/`Count-up`), state and rate, one Pause/Resume action, and in the
expanded view a **Concurrent timers** section with up to 5 switch-style
On/Off controls. The old `+5 min` and `−5 min` notification buttons are
removed; adjust time in the app screen instead. Notification actions update
the same persisted state as the app UI. See
[docs/notifications.md](docs/notifications.md) for layout and color details.
The zero-crossing alarm
is scheduled only for a running, armed Countdown timer with a positive value;
Count-up mode never schedules it.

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
- **Concurrent timer clocks:** concurrent timers are stored in Dart
  `SharedPreferences` on every platform and use wall-clock anchors on Android
  (the monotonic clock bridge applies to the main timer only). Within one run,
  wall-clock changes do not corrupt the stored value, and backward jumps are
  treated as zero elapsed time. After process termination or reboot on Android,
  a manual or NTP wall-clock change while the app was not running can skew the
  restored concurrent elapsed time; this is the same wall-clock limitation as
  the main timer after reboot.
- **Main timer clock changes:** within one boot Android uses
  `SystemClock.elapsedRealtime()` so manual or NTP wall-clock changes do not
  affect the running main balance. Across a device restart `elapsedRealtime`
  resets and wall-clock time is used; clock changes while the device is off
  cannot be detected.
- **Notification display refresh:** the ongoing notification is refreshed on
  app open, on every action, at the zero alarm, and from the foreground UI's
  1-second tick. It is not refreshed once per second in the background; the
  displayed number can lag the true value until one of those events.
- **Mode switch on Android notification actions:** notification actions do not
  include a mode toggle. Mode switching happens in the app UI, settles elapsed
  time with the old mode, preserves the value, and keeps the timer running in
  the new direction.
- **Android FGS restart after process kill:** `START_STICKY` asks the system to
  restart the service, but the OS may not do so on every device/version. If the
  FGS cannot be restarted from the background, a regular ongoing notification
  is shown instead; toggling Pause/Resume still works via the receiver, and
  opening the app restores the exact balance.
- **Notification permission denied:** the timer still works in-app, but
  ongoing notifications, quick actions and the zero-crossing alert are
  unavailable. The UI explains this and offers a shortcut to system settings.
- **iOS (portability, not parity):** iOS has no foreground-service equivalent
  for an undismissable ongoing notification that shows the live value, mode
  and multiplier, and the notification stays as last refreshed when the app is
  backgrounded. iOS also does not guarantee that notification action buttons
  execute app code after termination. The iOS implementation uses the same pure
  Dart timer engine (countdown and count-up), local SharedPreferences
  restoration for main and concurrent timers, and a local countdown
  zero-crossing alert via `flutter_local_notifications`; iOS notification
  behavior is not identical to Android.

## Manual real-device test steps (notification & restoration)

Automated unit/widget tests cover timer math, mode switching, concurrent timer
persistence, channel mapping and UI. Notification delivery, signing, and
process-kill behaviour must be verified on a real device (or an Android
emulator with Google APIs):

1. Install a debug build: `flutter run --debug` or `flutter build apk --debug`.
2. **Foreground countdown:** tap Start; confirm the ongoing notification shows
   the large current value, `Countdown`, state (`Running`) and rate (`1×`), with
   only a Pause/Resume button (no `+5 min` or `−5 min`). Verify Pause/Resume
   updates the in-app value immediately.
3. **Count-up mode:** select `Count-up` in the app (no dialog/snackbar; only
   the chip highlight changes), tap Start, confirm the value increases and the
   notification shows `Count-up` and the multiplier. Confirm no zero-crossing
   alert fires when the value passes zero. Switch back to `Countdown` while
   running: the timer must keep running, keep the value, and continue in the
   new direction; the notification must show the new mode after the next
   refresh/action.
4. **Background and expanded notification:** press Home; open the notification
   drawer and expand the notification. Confirm the timer value, status and
   concurrent rows are readable and aligned in both light and dark system
   mode, including with a large system font size. Use Pause/Resume and toggle
   a concurrent timer's switch-style On/Off control; confirm the change
   applies when you reopen the app and the exact value matches.
5. **Process termination:** with the main timer running, swipe the app away
   from Recents (or `adb shell am force-stop com.example.clockout_timer`), then
   use Pause/Resume and a concurrent timer On/Off button. Reopen the app and
   verify the value reflects both elapsed time and actions.
6. **Zero crossing:** set `+10 seconds` (Custom add), stay in Countdown,
   select `2×`, start, and lock the screen / background the app. Confirm a
   separate one-time "Clock-out time reached" alert after ~5 real seconds, no
   repeated alerts while negative, and the ongoing notification still present
   showing negative time.
7. **Concurrent timers:** add two named timers. Turn one switch on while the
   main timer is paused and confirm it stays inactive. Start the main timer in
   Count-up at `4×` and turn the second switch on; confirm both enabled timers
   run at 1× with the main timer. Pause and resume the main timer and confirm
   they follow it. Change the main timer mode while running and confirm both
   keep running. Turn one switch off and confirm only that timer stops. Use
   the pencil icon to rename and edit time, then confirm Reset and Delete ask
   for confirmation and leave the other timer and main timer unchanged. Confirm
   editing the value to zero is blocked and Reset clears it. Toggle the
   notification On/Off buttons and confirm the switches match after reopening
   the app. Confirm the stored time survives backgrounding, process
   termination, and app restart.
8. **Theme settings:** open Settings → Appearance. Switch System/Light/Dark,
   pick each color palette preview and switch Rounded/Crisp. Confirm the app,
   open sheet, dialogs, cards, fields and buttons update immediately while the
   sheet stays open, and that the main timer stays inside its ring in every
   theme and with long or negative values. Close and reopen the app to confirm
   the choices persist.
9. **Permission denial:** revoke `POST_NOTIFICATIONS` in system settings,
   restart the app, confirm the in-app warning, and verify Start/Pause/Reset,
   mode switching, concurrent timers, and custom multipliers still work.
10. **Reboot:** with the main timer and a concurrent timer running, reboot the
    device; verify values after the offline period, the restored notification,
    and a rescheduled countdown zero alarm.
11. **Android version checks:** repeat steps 4–6 on Android 13 (runtime
    permission), Android 14 (FGS `specialUse`), and Android 15+ (boot FGS
    restrictions); note any OEM-specific delays.
12. **Signed release check (before distribution):** after configuring signing
    as described in `docs/releasing.md`, build/sign with your release key,
    install the APK on a device, and verify the signer with
    `apksigner verify --print-certs <apk>` (not the Android debug certificate).

## Building, CI and releases

See [docs/building.md](docs/building.md) for prerequisites, manual command
line builds without Android Studio, debug APK builds, signing release APKs,
verifying signatures, and getting a release from GitHub Actions.

GitHub Actions workflows live in `.github/workflows/ci.yml` and
`.github/workflows/release.yml`. Pushing a matching `vX.Y.Z` tag builds a
signed universal APK, per-CPU APKs, an AAB, SHA-256 checksums and a GitHub
Release with generated notes. See [docs/releasing.md](docs/releasing.md) for
signing secrets, tag commands, release assets and Google Play separation.
