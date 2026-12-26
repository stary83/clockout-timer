package com.example.clockout_timer

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.max

/**
 * Reads and writes the Dart-owned concurrent timer list stored by
 * shared_preferences in `FlutterSharedPreferences` under
 * `flutter.clockout_timer.concurrent.v1`. Only the follow-main toggle and the
 * running state are changed here; the Dart controller reloads this list when
 * the app resumes.
 */
object ConcurrentStore {
  private const val PREFS_NAME = "FlutterSharedPreferences"
  private const val KEY = "flutter.clockout_timer.concurrent.v1"

  data class Timer(
    val id: String,
    val name: String,
    val elapsedMs: Long,
    val anchorEpochMs: Long,
    val anchorMonotonicMs: Long?,
    val bootId: String?,
    val isRunning: Boolean,
    val enabled: Boolean,
  )

  private fun prefs(context: Context) =
    context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

  @Synchronized
  fun list(context: Context): List<Timer> {
    val raw = prefs(context).getString(KEY, null) ?: return emptyList()
    return try {
      val array = JSONArray(raw)
      (0 until array.length()).mapNotNull { index ->
        array.optJSONObject(index)?.let { parse(it) }
      }
    } catch (_: Exception) {
      emptyList()
    }
  }

  private fun parse(obj: JSONObject): Timer = Timer(
    id = obj.optString("id"),
    name = obj.optString("name"),
    elapsedMs = obj.optLong("elapsedMs", 0L),
    anchorEpochMs = obj.optLong("anchorEpochMs", 0L),
    anchorMonotonicMs = if (obj.isNull("anchorMonotonicMs")) null
      else obj.optLong("anchorMonotonicMs"),
    bootId = if (obj.isNull("bootId")) null else obj.optString("bootId"),
    isRunning = obj.optBoolean("isRunning", false),
    enabled = obj.optBoolean("enabled", false),
  )

  private fun toJson(timer: Timer): JSONObject = JSONObject().apply {
    put("id", timer.id)
    put("name", timer.name)
    put("elapsedMs", timer.elapsedMs)
    put("anchorEpochMs", timer.anchorEpochMs)
    if (timer.anchorMonotonicMs != null) put("anchorMonotonicMs", timer.anchorMonotonicMs)
    else put("anchorMonotonicMs", JSONObject.NULL)
    if (timer.bootId != null) put("bootId", timer.bootId)
    else put("bootId", JSONObject.NULL)
    put("isRunning", timer.isRunning)
    put("enabled", timer.enabled)
  }

  private fun save(context: Context, timers: List<Timer>) {
    val array = JSONArray()
    timers.forEach { array.put(toJson(it)) }
    prefs(context).edit().putString(KEY, array.toString()).commit()
  }

  private fun elapsedRealMs(timer: Timer, now: TimerStore.ClockNow): Long {
    if (!timer.isRunning) return 0L
    val sameBoot = timer.bootId != null && timer.bootId == now.bootId
    if (sameBoot && timer.anchorMonotonicMs != null) {
      return max(0L, now.monotonicMs - timer.anchorMonotonicMs)
    }
    return max(0L, now.epochMs - timer.anchorEpochMs)
  }

  fun computeElapsedMs(timer: Timer, now: TimerStore.ClockNow): Long {
    if (!timer.isRunning) return timer.elapsedMs
    val next = timer.elapsedMs + elapsedRealMs(timer, now)
    return next.coerceAtMost(Long.MAX_VALUE - 1000L)
  }

  private fun settle(timer: Timer, now: TimerStore.ClockNow): Timer {
    if (!timer.isRunning) return timer
    return timer.copy(
      elapsedMs = computeElapsedMs(timer, now),
      anchorEpochMs = now.epochMs,
      anchorMonotonicMs = now.monotonicMs,
      bootId = now.bootId,
    )
  }

  @Synchronized
  fun toggle(context: Context, id: String, mainRunning: Boolean) {
    val now = TimerStore.now()
    val timers = list(context).toMutableList()
    val index = timers.indexOfFirst { it.id == id }
    if (index < 0) return
    val settled = settle(timers[index], now)
    val enabled = !settled.enabled
    timers[index] = settled.copy(
      enabled = enabled,
      isRunning = enabled && mainRunning,
      anchorEpochMs = now.epochMs,
      anchorMonotonicMs = now.monotonicMs,
      bootId = now.bootId,
    )
    save(context, timers)
  }

  @Synchronized
  fun syncWithMain(context: Context, mainRunning: Boolean) {
    val current = list(context)
    if (current.isEmpty()) return
    val now = TimerStore.now()
    var changed = false
    val updated = current.map { timer ->
      val shouldRun = timer.enabled && mainRunning
      if (timer.isRunning == shouldRun) {
        timer
      } else {
        changed = true
        val settled = settle(timer, now)
        settled.copy(
          isRunning = shouldRun,
          anchorEpochMs = now.epochMs,
          anchorMonotonicMs = now.monotonicMs,
          bootId = now.bootId,
        )
      }
    }
    if (changed) save(context, updated)
  }
}
