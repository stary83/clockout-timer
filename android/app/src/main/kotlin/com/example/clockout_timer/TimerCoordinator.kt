package com.example.clockout_timer

import android.content.Context

/** Applies side effects consistently after any state mutation or refresh. */
object TimerCoordinator {
  fun apply(context: Context, result: TimerStore.Result) {
    TimerNotifications.ensureChannels(context)
    ConcurrentStore.syncWithMain(context, result.state.isRunning)
    if (result.zeroCrossingAlert) {
      TimerNotifications.showZeroCrossingAlert(context, result)
    }
    if (result.state.isRunning) {
      TimerNotifications.scheduleZeroAlarm(context, result.state, result.now)
      TimerForegroundService.ensureStarted(context, result)
      TimerNotifications.showOngoing(context, result)
    } else {
      TimerNotifications.cancelZeroAlarm(context)
      TimerForegroundService.stop(context)
      if (TimerNotifications.canPost(context)) {
        TimerNotifications.showOngoing(context, result)
      } else {
        TimerNotifications.dismissOngoing(context)
      }
    }
    TimerBridge.notifyExternalChange(result)
  }
}
