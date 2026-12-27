# Android Notification Implementation

The ongoing notification is built entirely in native Kotlin. It does not use a
Flutter notification plugin, so Pause/Resume and concurrent timer switches
continue to work when the Flutter engine is not running. The timer rules and
state model are described in [TIMER_RULES.md](../TIMER_RULES.md).

## Layouts

`TimerNotifications.kt` builds two custom `RemoteViews` layouts under
`DecoratedCustomViewStyle`:

| State | Layout | Contents |
| --- | --- | --- |
| Collapsed | `res/layout/notification_timer_collapsed.xml` | Timer value and one status line (`Mode · Running/Paused · Rate`) |
| Expanded | `res/layout/notification_timer.xml` | Timer value, status line, divider, **Concurrent timers** title, up to 5 rows |

Why the earlier expanded view looked wrong:

- The same tall layout was used for both collapsed and expanded content. In
  the compact collapsed area the extra content was clipped, and expanded text
  could look shifted or cramped.
- The timer value was a fixed `38sp` with no line limit or auto-size, so large
  system font scales and long values could wrap or clip.
- The concurrent list had no divider, no minimum row height, and no explicit
  single-line/ellipsis constraints.

What changed:

- Separate collapsed and expanded layouts. The collapsed layout is only the
  timer value and status line.
- Timer values are single-line, `maxLines="1"`, `ellipsize="end"`,
  `includeFontPadding="false"` and use `autoSizeTextType="uniform"`
  (`30sp`–`16sp` collapsed, `36sp`–`18sp` expanded). On Android 8+ (API 26+)
  the value shrinks to fit instead of wrapping. On Android 7 (API 24–25)
  auto-size is ignored, but the single line still fits normal values.
- Status and concurrent names are single-line with `ellipsize="end"`.
- Concurrent rows have a `36dp` minimum height, vertical centering and a
  `10dp` gap between name, elapsed time and switch.
- Expanded layout hides the divider and **Concurrent timers** title when no
  concurrent timers exist.

## Colors and contrast

Custom notification views do not automatically recolor text for Android's
notification surface, so the layouts use explicit resources:

- `res/values/colors.xml` — primary/secondary text, divider and switch colors
  for light notification surfaces.
- `res/values-night/colors.xml` — the same roles for dark notification
  surfaces.

Android picks the resource set from the system night mode, matching the
notification shade background. Changing the in-app palette does not change the
native notification; it follows Android's light/dark mode.

## Concurrent timer switches

Android `RemoteViews` does not support a real `Switch` widget and does not
reliably allow changing backgrounds on click. Each row therefore contains two
pre-styled switch states:

- `notification_concurrent_toggle_on` — teal track, white thumb on the right.
- `notification_concurrent_toggle_off` — gray outlined track, white thumb on
  the left.

Kotlin shows exactly one state with `setViewVisibility`. This replaces the old
plain white square button (`@android:drawable/btn_default_small`). Both states
have the same `PendingIntent` for `ACTION_TOGGLE_CONCURRENT` with the timer ID
and a content description such as `Timer A: on. Tap to toggle.`

Tapping either state sends the broadcast to `TimerActionReceiver`. The
receiver calls `ConcurrentStore.toggle(app, id, mainRunning)` and then
`TimerCoordinator.apply(...)`, which updates the persisted Dart-owned
`FlutterSharedPreferences` list and refreshes the notification. The app
reloads the concurrent list on resume, so the in-app switch matches.

## Preserved behavior

- Main timer **Pause/Resume** is still one standard notification action.
- There are still no `+5 min` / `−5 min` notification actions.
- State still goes through `TimerStore` as the single writer.
- `TimerForegroundService` still hosts the notification with no polling loop
  and no wake lock.
- `TimerActionReceiver` still handles boot, package replace, time and timezone
  changes, and the inexact zero-crossing alarm.
- The zero-crossing alert remains a separate notification channel.

## Rendering limits and tests

- The notification layout is verified only by compilation and by widget/unit
  tests of the Dart side. Inflated notification appearance, font scaling,
  light/dark system surfaces, tap targets and process-death behavior must be
  checked on a physical Android device or emulator.
- Devices may limit custom notification layouts in expanded state, apply
  system contrast treatment, or delay notification updates in Doze. The
  displayed value can lag the exact balance between refreshes (see README
  limitations).
- Android 7 ignores TextView auto-size; text still uses single-line ellipsis.

## Manual device checklist

1. Start a countdown with two concurrent timers, one On and one Off.
2. Confirm the collapsed notification shows the timer and status without
   clipping, in both light and dark system mode.
3. Expand it: confirm value, status, divider, both rows and the switch shapes
   align correctly and have readable contrast.
4. Set system font size to Large and Largest: confirm the value shrinks or
   ellipsizes and does not overlap the status line.
5. Tap On/Off and confirm the switch flips, the app matches after reopening,
   and Pause/Resume still works after swiping the app away.
6. Test on Android 13+, Android 14 and Android 15+ if available.
