package com.example.clockout_timer

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Hosts the ongoing timer notification. This service does NOT loop, poll, or
 * hold a wake lock: all balance math is derived from persisted anchors, and
 * the zero-crossing alert uses an inexact AlarmManager alarm.
 *
 * Android 14+ requires an explicit foreground service type. `specialUse` is
 * the closest valid type for a user-visible countdown with quick controls;
 * it is declared in AndroidManifest.xml with a subtype explanation.
 */
class TimerForegroundService : Service() {
  companion object {
    @Volatile
    var isRunning: Boolean = false

    fun ensureStarted(context: Context, result: TimerStore.Result) {
      if (isRunning) {
        TimerNotifications.showOngoing(context, result)
        return
      }
      val intent = Intent(context, TimerForegroundService::class.java)
      try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
          context.startForegroundService(intent)
        } else {
          context.startService(intent)
        }
      } catch (e: Exception) {
        // Background FGS start can be restricted by the OS (e.g. after a kill
        // or a delayed alarm). Fall back to an ordinary ongoing notification;
        // the balance is still derived from the anchors and restored on open.
        if (e.javaClass.name.contains("ForegroundServiceStartNotAllowed")) {
          TimerNotifications.showOngoing(context, result)
        } else {
          throw e
        }
      }
    }

    fun stop(context: Context) {
      isRunning = false
      context.stopService(Intent(context, TimerForegroundService::class.java))
    }
  }

  override fun onBind(intent: Intent?): IBinder? = null

  override fun onCreate() {
    super.onCreate()
    TimerNotifications.ensureChannels(this)
  }

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    isRunning = true
    TimerNotifications.ensureChannels(this)
    val result = TimerStore.refresh(this)
    val notification = TimerNotifications.buildOngoing(this, result).build()
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
      startForeground(
        TimerNotifications.ONGOING_ID,
        notification,
        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
      )
    } else {
      startForeground(TimerNotifications.ONGOING_ID, notification)
    }
    TimerNotifications.scheduleZeroAlarm(this, result.state, result.now)
    return START_STICKY
  }

  override fun onDestroy() {
    isRunning = false
    super.onDestroy()
  }
}
