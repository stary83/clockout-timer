package com.example.clockout_timer

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** MethodChannel bridge between Dart and the native Android timer store. */
object TimerBridge {
  const val CHANNEL = "clockout_timer/timer"

  interface Host {
    fun requestNotificationPermission(callback: (Boolean) -> Unit)
  }

  private var channel: MethodChannel? = null
  var host: Host? = null

  fun attach(channel: MethodChannel) {
    this.channel = channel
  }

  fun detach() {
    channel = null
  }

  fun notifyExternalChange(result: TimerStore.Result) {
    val payload = result.toMap()
    val invoke = Runnable {
      try {
        channel?.invokeMethod("onExternalStateChange", payload)
      } catch (_: Exception) {
        // No attached Flutter engine (e.g. process restarted by a receiver).
      }
    }
    if (Looper.myLooper() == Looper.getMainLooper()) invoke.run()
    else Handler(Looper.getMainLooper()).post(invoke)
  }

  fun permissionStatus(context: Context): String {
    val enabled = TimerNotifications.canPost(context)
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
      return if (enabled) "notRequired" else "denied"
    }
    val granted = ActivityCompat.checkSelfPermission(
      context,
      Manifest.permission.POST_NOTIFICATIONS,
    ) == PackageManager.PERMISSION_GRANTED
    return if (granted && enabled) "granted" else "denied"
  }

  fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
    try {
      when (call.method) {
        "getState" -> result.success(TimerStore.refresh(context).toMap())
        "refresh" -> {
          val state = TimerStore.refresh(context)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "start", "resume" -> {
          val state = TimerStore.start(context)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "pause" -> {
          val state = TimerStore.pause(context)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "reset" -> {
          val state = TimerStore.reset(context)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "adjust" -> {
          val delta = (call.argument<Number>("deltaMs") ?: 0).toLong()
          val state = TimerStore.adjust(context, delta)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "setMultiplier" -> {
          val micros = (call.argument<Number>("multiplierMicros") ?: 0).toLong()
          val state = TimerStore.setMultiplier(context, micros)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "setMode" -> {
          val mode = call.argument<String>("mode") ?: TimerStore.MODE_COUNTDOWN
          val state = TimerStore.setMode(context, mode)
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "setAlertOptions" -> {
          val state = TimerStore.setAlertOptions(
            context,
            call.argument<Boolean>("sound"),
            call.argument<Boolean>("vibration"),
          )
          TimerCoordinator.apply(context, state)
          result.success(state.toMap())
        }
        "permissionStatus" -> result.success(permissionStatus(context))
        "requestNotificationPermission" -> {
          if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            host?.requestNotificationPermission { granted ->
              val status = if (granted && TimerNotifications.canPost(context)) "granted" else "denied"
              result.success(status)
              try {
                channel?.invokeMethod("onPermissionChanged", status)
              } catch (_: Exception) {}
            } ?: result.success(permissionStatus(context))
          } else {
            result.success(permissionStatus(context))
          }
        }
        "openNotificationSettings" -> {
          TimerNotifications.openNotificationSettings(context)
          result.success(null)
        }
        else -> result.notImplemented()
      }
    } catch (e: IllegalArgumentException) {
      result.error("INVALID_ARGUMENT", e.message, null)
    } catch (e: Exception) {
      result.error("TIMER_ERROR", e.message, null)
    }
  }
}
