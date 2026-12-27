package com.example.clockout_timer

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import kotlin.math.max

object TimerNotifications {
  const val ONGOING_ID = 1001
  const val ALERT_ID = 1002
  const val CHANNEL_ONGOING = "clockout_timer_ongoing"
  const val CHANNEL_ALERT = "clockout_timer_alert"

  const val ACTION_PAUSE = "com.example.clockout_timer.ACTION_PAUSE"
  const val ACTION_RESUME = "com.example.clockout_timer.ACTION_RESUME"
  const val ACTION_TOGGLE_CONCURRENT =
    "com.example.clockout_timer.ACTION_TOGGLE_CONCURRENT"
  const val EXTRA_TIMER_ID = "timerId"
  const val ACTION_ZERO_ALARM = "com.example.clockout_timer.ACTION_ZERO_ALARM"

  fun ensureChannels(context: Context) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val manager = context.getSystemService(NotificationManager::class.java) ?: return
    val ongoing = NotificationChannel(
      CHANNEL_ONGOING,
      "Timer",
      NotificationManager.IMPORTANCE_LOW,
    ).apply {
      description = "Ongoing clock-out balance and quick controls"
      setSound(null, null)
      enableVibration(false)
      setShowBadge(false)
    }
    val alert = NotificationChannel(
      CHANNEL_ALERT,
      "Zero-crossing alert",
      NotificationManager.IMPORTANCE_HIGH,
    ).apply {
      description = "One-time alert when the balance passes below zero"
    }
    manager.createNotificationChannel(ongoing)
    manager.createNotificationChannel(alert)
  }

  fun canPost(context: Context): Boolean {
    if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      return ActivityCompat.checkSelfPermission(
        context,
        Manifest.permission.POST_NOTIFICATIONS,
      ) == PackageManager.PERMISSION_GRANTED
    }
    return true
  }

  private fun openAppPendingIntent(context: Context): PendingIntent {
    val intent = Intent(context, MainActivity::class.java).apply {
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
        Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    return PendingIntent.getActivity(
      context,
      0,
      intent,
      PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
  }

  private fun actionPendingIntent(context: Context, action: String, requestCode: Int): PendingIntent {
    val intent = Intent(context, TimerActionReceiver::class.java).setAction(action)
    return PendingIntent.getBroadcast(
      context,
      requestCode,
      intent,
      PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
  }

  private fun addActions(builder: NotificationCompat.Builder, context: Context, running: Boolean) {
    builder.addAction(
      if (running) R.drawable.ic_action_pause else R.drawable.ic_action_play,
      if (running) "Pause" else "Resume",
      actionPendingIntent(context, if (running) ACTION_PAUSE else ACTION_RESUME, 1),
    )
  }

  private fun concurrentTogglePendingIntent(
    context: Context,
    timerId: String,
  ): PendingIntent {
    val intent = Intent(context, TimerActionReceiver::class.java)
      .setAction(ACTION_TOGGLE_CONCURRENT)
      .putExtra(EXTRA_TIMER_ID, timerId)
    return PendingIntent.getBroadcast(
      context,
      timerId.hashCode(),
      intent,
      PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
  }

  /**
   * Collapsed and expanded notifications use separate layouts. The collapsed
   * layout is short enough for the system's compact content area, while the
   * expanded layout adds a divider and the concurrent timer controls. The
   * timer value uses a single line with auto-sizing, so large system font
   * scales and long values shrink instead of overlapping or clipping.
   */
  private fun buildContentView(
    context: Context,
    result: TimerStore.Result,
    expanded: Boolean,
  ): RemoteViews {
    val state = result.state
    val formatted = TimerStore.formatBalanceMs(result.balanceMs)
    val rate = TimerStore.formatMultiplier(state.multiplierMicros)
    val modeLabel = if (state.mode == TimerStore.MODE_COUNTUP) "Count-up" else "Countdown"
    val stateLabel = if (state.isRunning) "Running" else "Paused"
    val layout = if (expanded) R.layout.notification_timer
      else R.layout.notification_timer_collapsed
    val views = RemoteViews(context.packageName, layout)
    views.setTextViewText(R.id.notification_timer_value, formatted)
    views.setTextViewText(
      R.id.notification_timer_status,
      "$modeLabel · $stateLabel · $rate",
    )
    if (!expanded) return views

    val timers = ConcurrentStore.list(context).take(5)
    if (timers.isEmpty()) {
      views.setViewVisibility(R.id.notification_concurrent_divider, View.GONE)
      views.setViewVisibility(R.id.notification_concurrent_title, View.GONE)
      return views
    }
    views.setViewVisibility(R.id.notification_concurrent_divider, View.VISIBLE)
    views.setViewVisibility(R.id.notification_concurrent_title, View.VISIBLE)
    for (timer in timers) {
      val row = RemoteViews(context.packageName, R.layout.notification_concurrent_row)
      row.setTextViewText(R.id.notification_concurrent_name, timer.name)
      row.setTextViewText(
        R.id.notification_concurrent_time,
        TimerStore.formatBalanceMs(ConcurrentStore.computeElapsedMs(timer, result.now)),
      )
      // Two pre-styled switch states are shown/hidden instead of changing a
      // background dynamically. RemoteViews supports visibility reliably on
      // every Android version, and the switch look matches the app toggle.
      row.setViewVisibility(
        R.id.notification_concurrent_toggle_on,
        if (timer.enabled) View.VISIBLE else View.GONE,
      )
      row.setViewVisibility(
        R.id.notification_concurrent_toggle_off,
        if (timer.enabled) View.GONE else View.VISIBLE,
      )
      val description =
        "${timer.name}: ${if (timer.enabled) "on" else "off"}. Tap to toggle."
      val toggleIntent = concurrentTogglePendingIntent(context, timer.id)
      row.setOnClickPendingIntent(R.id.notification_concurrent_toggle_on, toggleIntent)
      row.setOnClickPendingIntent(R.id.notification_concurrent_toggle_off, toggleIntent)
      row.setContentDescription(R.id.notification_concurrent_toggle_on, description)
      row.setContentDescription(R.id.notification_concurrent_toggle_off, description)
      views.addView(R.id.notification_concurrent_container, row)
    }
    return views
  }

  fun buildOngoing(context: Context, result: TimerStore.Result): NotificationCompat.Builder {
    ensureChannels(context)
    val state = result.state
    val formatted = TimerStore.formatBalanceMs(result.balanceMs)
    val rate = TimerStore.formatMultiplier(state.multiplierMicros)
    val modeLabel = if (state.mode == TimerStore.MODE_COUNTUP) "Count-up" else "Countdown"
    val stateLabel = if (state.isRunning) "Running" else "Paused"
    val content = buildContentView(context, result, expanded = false)
    val bigContent = buildContentView(context, result, expanded = true)
    val builder = NotificationCompat.Builder(context, CHANNEL_ONGOING)
      .setSmallIcon(R.drawable.ic_stat_timer)
      .setContentTitle(formatted)
      .setContentText("$modeLabel · $stateLabel · $rate")
      .setStyle(NotificationCompat.DecoratedCustomViewStyle())
      .setCustomContentView(content)
      .setCustomBigContentView(bigContent)
      .setContentIntent(openAppPendingIntent(context))
      .setOngoing(state.isRunning)
      .setOnlyAlertOnce(true)
      .setSilent(true)
      .setCategory(NotificationCompat.CATEGORY_PROGRESS)
      .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
      .setPriority(NotificationCompat.PRIORITY_LOW)
    addActions(builder, context, state.isRunning)
    return builder
  }

  fun showOngoing(context: Context, result: TimerStore.Result) {
    if (!canPost(context)) return
    NotificationManagerCompat.from(context).notify(ONGOING_ID, buildOngoing(context, result).build())
  }

  fun dismissOngoing(context: Context) {
    NotificationManagerCompat.from(context).cancel(ONGOING_ID)
  }

  fun showZeroCrossingAlert(context: Context, result: TimerStore.Result) {
    if (!canPost(context)) return
    ensureChannels(context)
    val state = result.state
    val builder = NotificationCompat.Builder(context, CHANNEL_ALERT)
      .setSmallIcon(R.drawable.ic_stat_timer)
      .setContentTitle("Clock-out time reached")
      .setContentText("Balance ${TimerStore.formatBalanceMs(result.balanceMs)}")
      .setStyle(
        NotificationCompat.BigTextStyle().bigText(
          "Clock-out time reached. Balance " +
            TimerStore.formatBalanceMs(result.balanceMs) +
            " and continuing at ${TimerStore.formatMultiplier(state.multiplierMicros)}.",
        ),
      )
      .setContentIntent(openAppPendingIntent(context))
      .setAutoCancel(true)
      .setCategory(NotificationCompat.CATEGORY_ALARM)
      .setPriority(NotificationCompat.PRIORITY_HIGH)
    if (state.alertSoundEnabled) {
      builder.setSound(Settings.System.DEFAULT_NOTIFICATION_URI)
    } else {
      builder.setSound(null)
    }
    if (state.alertVibrationEnabled) {
      builder.setVibrate(longArrayOf(0, 300, 150, 300))
    } else {
      builder.setVibrate(null)
    }
    NotificationManagerCompat.from(context).notify(ALERT_ID, builder.build())
  }

  private fun alarmPendingIntent(context: Context): PendingIntent {
    val intent = Intent(context, TimerActionReceiver::class.java).setAction(ACTION_ZERO_ALARM)
    return PendingIntent.getBroadcast(
      context,
      99,
      intent,
      PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
  }

  /**
   * Inexact `setAndAllowWhileIdle` alarm at the balance's zero crossing.
   * No exact-alarm permission or wake lock is requested; Doze or battery
   * saver may delay delivery, and the balance is always recomputed from the
   * anchor when the alarm fires or the app opens.
   */
  fun scheduleZeroAlarm(context: Context, state: TimerStore.State, now: TimerStore.ClockNow) {
    cancelZeroAlarm(context)
    val remaining = TimerStore.remainingRealMs(state, now) ?: return
    val trigger = SystemClock.elapsedRealtime() + max(0L, remaining)
    val manager = context.getSystemService(AlarmManager::class.java) ?: return
    manager.setAndAllowWhileIdle(
      AlarmManager.ELAPSED_REALTIME_WAKEUP,
      trigger,
      alarmPendingIntent(context),
    )
  }

  fun cancelZeroAlarm(context: Context) {
    val pending = alarmPendingIntent(context)
    val manager = context.getSystemService(AlarmManager::class.java) ?: return
    manager.cancel(pending)
  }

  fun openNotificationSettings(context: Context) {
    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
        putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
      }
    } else {
      Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
        data = android.net.Uri.fromParts("package", context.packageName, null)
      }
    }
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    try {
      context.startActivity(intent)
    } catch (_: Exception) {
      // Some OEMs do not implement the notification settings action.
    }
  }
}
