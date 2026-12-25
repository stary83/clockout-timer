/// Largest signed 64-bit integer (matches Java/Kotlin `Long.MAX_VALUE`).
const int maxInt64 = 9223372036854775807;

/// Multiplier is stored as an integer number of micro-units to avoid any
/// floating-point value in persisted state or elapsed-time calculations.
const int multiplierScale = 1000000;
const int minMultiplierMicros = 100000; // 0.1x
const int maxMultiplierMicros = 10000000; // 10x

/// The standard multiplier presets shown in the UI.
const List<int> multiplierPresets = <int>[
  500000, // 0.5x
  1000000, // 1x
  2000000, // 2x
  4000000, // 4x
];

/// Parses a user-entered multiplier without using floating-point arithmetic.
///
/// Accepts up to three decimal places, with `.` or `,` as the decimal
/// separator, in the inclusive range 0.1x–10x. Returns `null` when invalid.
int? parseMultiplier(String raw) {
  final input = raw.trim();
  final match = RegExp(r'^(\d{1,2})(?:[.,](\d{1,3}))?$').firstMatch(input);
  if (match == null) return null;

  final whole = int.parse(match.group(1)!);
  final fractionText = match.group(2) ?? '';
  final fraction = fractionText.isEmpty
      ? 0
      : int.parse(fractionText.padRight(3, '0'));
  final micros = whole * multiplierScale + fraction * 1000;
  if (micros < minMultiplierMicros || micros > maxMultiplierMicros) {
    return null;
  }
  return micros;
}

bool isValidMultiplierMicros(int micros) =>
    micros >= minMultiplierMicros && micros <= maxMultiplierMicros;

/// Formats a micro-multiplier for display, e.g. `0.5×`, `1×`, `2.25×`.
String formatMultiplier(int micros) {
  final units = micros ~/ multiplierScale;
  final fraction = micros % multiplierScale;
  if (fraction == 0) return '$units×';
  final trimmed = fraction.toString().padLeft(6, '0').replaceFirst(RegExp(r'0+$'), '');
  return '$units.$trimmed×';
}

/// Maps an elapsed real duration and an integer micro-multiplier to the number
/// of balance milliseconds that have elapsed. Uses integer (BigInt) arithmetic
/// so even very long durations at 10x cannot overflow.
int elapsedBalanceMs(int elapsedRealMs, int multiplierMicros) {
  if (elapsedRealMs <= 0 || multiplierMicros <= 0) return 0;
  final product = BigInt.from(elapsedRealMs) * BigInt.from(multiplierMicros);
  final balanceDelta = product ~/ BigInt.from(multiplierScale);
  return balanceDelta > BigInt.from(maxInt64)
      ? maxInt64
      : balanceDelta.toInt();
}

/// Formats a signed integer millisecond balance as `HH:MM:SS`.
///
/// Magnitude is rounded up to whole seconds so `00:00` appears only at exactly
/// zero and `−00:00` never appears. Negative values use U+2212 MINUS SIGN.
String formatBalanceMs(int balanceMs) {
  final totalSeconds = balanceMs <= 0
      ? ((-balanceMs) + 999) ~/ 1000
      : (balanceMs + 999) ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final digits = '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
  if (balanceMs < 0) return '−$digits';
  return digits;
}

/// Short human-readable label for a positive duration preset, e.g. `15 min`.
String formatPresetLabel(int durationMs) {
  final minutes = durationMs ~/ 60000;
  if (minutes >= 60 && minutes % 60 == 0) return '${minutes ~/ 60} hr';
  return '$minutes min';
}
