package com.example.clockout_timer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles notification actions, the inexact zero-crossing alarm, boot and
 * system clock broadcasts. Runs entirely in native Android code so actions
 * update the same persisted state even when the Flutter process is not alive.
 */
class TimerActionReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    val app = context.applicationContext
    try {
      when (intent.action) {
        TimerNotifications.ACTION_PAUSE -> {
          TimerCoordinator.apply(app, TimerStore.pause(app))
        }
        TimerNotifications.ACTION_RESUME -> {
          TimerCoordinator.apply(app, TimerStore.start(app))
        }
        TimerNotifications.ACTION_TOGGLE_CONCURRENT -> {
          val id = intent.getStringExtra(TimerNotifications.EXTRA_TIMER_ID)
          if (id != null) {
            val mainRunning = TimerStore.load(app).isRunning
            ConcurrentStore.toggle(app, id, mainRunning)
            TimerCoordinator.apply(app, TimerStore.refresh(app))
          }
        }
        TimerNotifications.ACTION_ZERO_ALARM,
        Intent.ACTION_BOOT_COMPLETED,
        Intent.ACTION_MY_PACKAGE_REPLACED,
        Intent.ACTION_TIME_CHANGED,
        Intent.ACTION_TIMEZONE_CHANGED,
        -> TimerCoordinator.apply(app, TimerStore.refresh(app))
      }
    } catch (_: Exception) {
      // Never crash a broadcast receiver; state remains persisted and will be
      // reconciled the next time the app or alarm runs.
    }
  }
}
