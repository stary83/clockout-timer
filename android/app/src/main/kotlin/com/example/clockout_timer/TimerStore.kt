package com.example.clockout_timer

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import com.example.clockout_timer.TimerMath.maxInt64
import org.json.JSONObject
import java.math.BigInteger
import kotlin.math.max

/**
 * Single writer for persisted timer state on Android. Both the Flutter UI
 * (via TimerBridge) and OS notification actions (via TimerActionReceiver) go
 * through this store, so state can never diverge.
 *
 * The schema matches lib/domain/timer_state.dart exactly.
 */
object TimerStore {
  private const val PREFS_NAME = "clockout_timer_state"
  private const val KEY_SNAPSHOT = "snapshot_v1"
  const val SCALE = 1_000_000L
  const val MIN_MULTIPLIER = 100_000L
  const val MAX_MULTIPLIER = 10_000_000L
  const val DEFAULT_MULTIPLIER = SCALE
  const val MODE_COUNTDOWN = "countdown"
  const val MODE_COUNTUP = "countup"

  fun normalizeMode(mode: String?): String =
    if (mode == MODE_COUNTUP) MODE_COUNTUP else MODE_COUNTDOWN

  data class State(
    val balanceMs: Long,
    val anchorEpochMs: Long,
    val anchorMonotonicMs: Long?,
    val bootId: String?,
    val isRunning: Boolean,
    val multiplierMicros: Long,
    val zeroAlertArmed: Boolean,
    val alertSoundEnabled: Boolean = true,
    val alertVibrationEnabled: Boolean = true,
    val mode: String = MODE_COUNTDOWN,
  ) {
    fun toJson(): JSONObject = JSONObject().apply {
      put("balanceMs", balanceMs)
      put("anchorEpochMs", anchorEpochMs)
      if (anchorMonotonicMs != null) put("anchorMonotonicMs", anchorMonotonicMs)
      else put("anchorMonotonicMs", JSONObject.NULL)
      if (bootId != null) put("bootId", bootId)
      else put("bootId", JSONObject.NULL)
      put("isRunning", isRunning)
      put("multiplierMicros", multiplierMicros)
      put("zeroAlertArmed", zeroAlertArmed)
      put("alertSoundEnabled", alertSoundEnabled)
      put("alertVibrationEnabled", alertVibrationEnabled)
      put("mode", mode)
    }

    fun toMap(): Map<String, Any?> = mapOf(
      "balanceMs" to balanceMs,
      "anchorEpochMs" to anchorEpochMs,
      "anchorMonotonicMs" to anchorMonotonicMs,
      "bootId" to bootId,
      "isRunning" to isRunning,
      "multiplierMicros" to multiplierMicros,
      "zeroAlertArmed" to zeroAlertArmed,
      "alertSoundEnabled" to alertSoundEnabled,
      "alertVibrationEnabled" to alertVibrationEnabled,
      "mode" to mode,
    )
  }

  data class ClockNow(
    val epochMs: Long,
    val monotonicMs: Long,
    val bootId: String,
  ) {
    fun toMap(): Map<String, Any?> = mapOf(
      "epochMs" to epochMs,
      "monotonicMs" to monotonicMs,
      "bootId" to bootId,
    )
  }

  data class Result(
    val state: State,
    val balanceMs: Long,
    val now: ClockNow,
    val zeroCrossingAlert: Boolean,
  ) {
    fun toMap(): Map<String, Any?> = mapOf(
      "snapshot" to state.toMap(),
      "balanceMs" to balanceMs,
      "now" to now.toMap(),
      "zeroCrossingAlert" to zeroCrossingAlert,
    )
  }

  private fun prefs(context: Context): SharedPreferences =
    context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

  /** Boot-stable identifier: wall-clock boot instant rounded to 10 seconds. */
  fun currentBootId(): String {
    val approximateBootEpoch = System.currentTimeMillis() - SystemClock.elapsedRealtime()
    return "boot-" + (approximateBootEpoch / 10_000L) * 10_000L
  }

  fun now(): ClockNow = ClockNow(
    epochMs = System.currentTimeMillis(),
    monotonicMs = SystemClock.elapsedRealtime(),
    bootId = currentBootId(),
  )

  fun defaultState(): State {
    val now = now()
    return State(
      balanceMs = 0L,
      anchorEpochMs = now.epochMs,
      anchorMonotonicMs = now.monotonicMs,
      bootId = now.bootId,
      isRunning = false,
      multiplierMicros = DEFAULT_MULTIPLIER,
      zeroAlertArmed = true,
    )
  }

  @Synchronized
  fun load(context: Context): State {
    val raw = prefs(context).getString(KEY_SNAPSHOT, null) ?: return defaultState()
    return try {
      val json = JSONObject(raw)
      State(
        balanceMs = json.getLong("balanceMs"),
        anchorEpochMs = json.getLong("anchorEpochMs"),
        anchorMonotonicMs = json.optLong("anchorMonotonicMs", -1L).let {
          if (json.isNull("anchorMonotonicMs")) null else it
        },
        bootId = if (json.isNull("bootId")) null else json.optString("bootId"),
        isRunning = json.optBoolean("isRunning", false),
        multiplierMicros = json.optLong("multiplierMicros", DEFAULT_MULTIPLIER)
          .coerceIn(MIN_MULTIPLIER, MAX_MULTIPLIER),
        zeroAlertArmed = json.optBoolean("zeroAlertArmed", true),
        alertSoundEnabled = json.optBoolean("alertSoundEnabled", true),
        alertVibrationEnabled = json.optBoolean("alertVibrationEnabled", true),
        mode = normalizeMode(json.optString("mode", MODE_COUNTDOWN)),
      )
    } catch (_: Exception) {
      defaultState()
    }
  }

  @Synchronized
  private fun save(context: Context, state: State) {
    prefs(context).edit().putString(KEY_SNAPSHOT, state.toJson().toString()).commit()
  }

  private fun elapsedRealMs(state: State, now: ClockNow): Long {
    if (!state.isRunning) return 0L
    val sameBoot = state.bootId != null && state.bootId == now.bootId
    if (sameBoot && state.anchorMonotonicMs != null) {
      return max(0L, now.monotonicMs - state.anchorMonotonicMs!!)
    }
    return max(0L, now.epochMs - state.anchorEpochMs)
  }

  private fun clamp64(value: BigInteger): Long = when {
    value > BigInteger.valueOf(maxInt64 - 1000L) -> maxInt64 - 1000L
    value < BigInteger.valueOf(-maxInt64 + 1000L) -> -maxInt64 + 1000L
    else -> value.toLong()
  }

  fun computeBalanceMs(state: State, now: ClockNow): Long {
    if (!state.isRunning) return state.balanceMs
    val elapsed = elapsedRealMs(state, now)
    if (elapsed <= 0L) return state.balanceMs
    val delta = (BigInteger.valueOf(elapsed) * BigInteger.valueOf(state.multiplierMicros))
      .divide(BigInteger.valueOf(SCALE))
    val base = BigInteger.valueOf(state.balanceMs)
    return clamp64(
      if (state.mode == MODE_COUNTUP) base.add(delta) else base.subtract(delta),
    )
  }

  private fun anchor(state: State, now: ClockNow, balanceMs: Long): State = state.copy(
    balanceMs = balanceMs,
    anchorEpochMs = now.epochMs,
    anchorMonotonicMs = now.monotonicMs,
    bootId = now.bootId,
  )

  private fun settle(state: State, now: ClockNow): State =
    if (state.isRunning) anchor(state, now, computeBalanceMs(state, now)) else state

  private fun result(state: State, now: ClockNow, alert: Boolean): Result =
    Result(state, computeBalanceMs(state, now), now, alert)

  @Synchronized
  fun refresh(context: Context): Result {
    val state = load(context)
    val now = now()
    val current = computeBalanceMs(state, now)
    val crossed = state.mode == MODE_COUNTDOWN && state.isRunning &&
      state.zeroAlertArmed && state.balanceMs > 0L && current <= 0L
    val updated = if (crossed) state.copy(zeroAlertArmed = false) else state
    if (crossed) save(context, updated)
    return result(updated, now, crossed)
  }

  @Synchronized
  fun start(context: Context): Result {
    val now = now()
    val settled = settle(load(context), now)
    val updated = anchor(settled, now, settled.balanceMs).copy(isRunning = true)
    save(context, updated)
    return result(updated, now, false)
  }

  @Synchronized
  fun pause(context: Context): Result {
    val now = now()
    val settled = settle(load(context), now)
    val updated = settled.copy(isRunning = false)
    save(context, updated)
    return result(updated, now, false)
  }

  @Synchronized
  fun reset(context: Context): Result {
    val now = now()
    val previous = load(context)
    val updated = defaultState().copy(
      anchorEpochMs = now.epochMs,
      anchorMonotonicMs = now.monotonicMs,
      bootId = now.bootId,
      multiplierMicros = previous.multiplierMicros,
      alertSoundEnabled = previous.alertSoundEnabled,
      alertVibrationEnabled = previous.alertVibrationEnabled,
      mode = previous.mode,
    )
    save(context, updated)
    return result(updated, now, false)
  }

  @Synchronized
  fun adjust(context: Context, deltaMs: Long): Result {
    val now = now()
    val settled = settle(load(context), now)
    val nextBalance = clamp64(BigInteger.valueOf(settled.balanceMs).add(BigInteger.valueOf(deltaMs)))
    val crossed = settled.mode == MODE_COUNTDOWN && settled.zeroAlertArmed && settled.isRunning &&
      settled.balanceMs > 0L && nextBalance <= 0L
    val updated = anchor(settled, now, nextBalance).copy(
      zeroAlertArmed = if (crossed) false else (nextBalance > 0L || settled.zeroAlertArmed),
    )
    save(context, updated)
    return result(updated, now, crossed)
  }

  /**
   * Switches between countdown and count-up. Elapsed time is settled with the
   * old mode first, the current value is preserved, and the running state is
   * kept so a running timer continues in the new direction. Selecting the
   * current mode is a no-op.
   */
  @Synchronized
  fun setMode(context: Context, mode: String): Result {
    require(mode == MODE_COUNTDOWN || mode == MODE_COUNTUP) {
      "Mode out of allowed values: $mode"
    }
    val now = now()
    val state = load(context)
    if (state.mode == mode) return result(state, now, false)
    val settled = settle(state, now)
    val rearmed = settled.balanceMs > 0L || settled.zeroAlertArmed
    val updated = anchor(settled, now, settled.balanceMs).copy(
      mode = mode,
      zeroAlertArmed = rearmed,
    )
    save(context, updated)
    return result(updated, now, false)
  }

  @Synchronized
  fun setMultiplier(context: Context, multiplierMicros: Long): Result {
    require(multiplierMicros in MIN_MULTIPLIER..MAX_MULTIPLIER) {
      "Multiplier out of allowed range: $multiplierMicros"
    }
    val now = now()
    val settled = settle(load(context), now)
    val updated = anchor(settled, now, settled.balanceMs)
      .copy(multiplierMicros = multiplierMicros)
    save(context, updated)
    return result(updated, now, false)
  }

  @Synchronized
  fun setAlertOptions(
    context: Context,
    sound: Boolean?,
    vibration: Boolean?,
  ): Result {
    val state = load(context)
    val updated = state.copy(
      alertSoundEnabled = sound ?: state.alertSoundEnabled,
      alertVibrationEnabled = vibration ?: state.alertVibrationEnabled,
    )
    save(context, updated)
    return result(updated, now(), false)
  }

  /** Remaining real milliseconds until the positive balance reaches zero. */
  fun remainingRealMs(state: State, now: ClockNow): Long? {
    if (!state.isRunning || !state.zeroAlertArmed) return null
    if (state.mode != MODE_COUNTDOWN) return null
    val balance = computeBalanceMs(state, now)
    if (balance <= 0L) return null
    val micros = (BigInteger.valueOf(balance) * BigInteger.valueOf(SCALE) +
      BigInteger.valueOf(state.multiplierMicros - 1L)) /
      BigInteger.valueOf(state.multiplierMicros)
    return if (micros > BigInteger.valueOf(maxInt64)) null else micros.toLong()
  }

  /** Formats balance as HH:MM:SS with U+2212 minus for negative values. */
  fun formatBalanceMs(balanceMs: Long): String {
    val absMs = if (balanceMs == Long.MIN_VALUE) Long.MAX_VALUE else kotlin.math.abs(balanceMs)
    val totalSeconds = (absMs + 999L) / 1000L
    val hours = totalSeconds / 3600L
    val minutes = (totalSeconds % 3600L) / 60L
    val seconds = totalSeconds % 60L
    val text = "%02d:%02d:%02d".format(hours, minutes, seconds)
    return if (balanceMs < 0L) "−$text" else text
  }

  fun formatMultiplier(micros: Long): String {
    val units = micros / SCALE
    val fraction = micros % SCALE
    if (fraction == 0L) return "${units}×"
    val trimmed = fraction.toString().padStart(6, '0').trimEnd('0')
    return "$units.$trimmed×"
  }
}

object TimerMath {
  const val maxInt64 = Long.MAX_VALUE
}
