/// A user-saved preset for quickly adjusting the timer.
class Preset {
  const Preset({
    required this.id,
    required this.name,
    required this.durationMs,
    required this.multiplierMicros,
    required this.action,
  });

  /// Unique identifier for the preset. Can be a UUID or timestamp-based string.
  final String id;

  /// User-visible name for the preset (e.g., "Lunch Break", "Morning Session").
  final String name;

  /// Duration in milliseconds. Positive values for addition, negative stored as-is.
  final int durationMs;

  /// Multiplier applied when using this preset (default 1x if null).
  final int multiplierMicros;

  /// Whether to set the balance to this duration or add it to current balance.
  final PresetAction action;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'durationMs': durationMs,
        'multiplierMicros': multiplierMicros,
        'action': action.index,
      };

  factory Preset.fromJson(Map<String, dynamic> json) => Preset(
        id: json['id'] as String,
        name: json['name'] as String,
        durationMs: (json['durationMs'] as num).toInt(),
        multiplierMicros: (json['multiplierMicros'] as num?)?.toInt() ?? 1000000,
        action: PresetAction.values[json['action'] as int? ?? 0],
      );

  /// Formatted duration for display (e.g., "15 min", "1 hr").
  String get formattedDuration => _formatDuration(durationMs.abs());

  /// Formatted multiplier for display (e.g., "1×", "2×").
  String get formattedMultiplier => _formatMultiplier(multiplierMicros);

  static String _formatDuration(int ms) {
    final totalSeconds = (ms + 999) ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0 && minutes == 0) {
      return '$hours hr';
    }
    if (hours > 0) {
      return '$hours hr $minutes min';
    }
    return '$minutes min';
  }

  static String _formatMultiplier(int micros) {
    final units = micros ~/ 1000000;
    final fraction = micros % 1000000;
    if (fraction == 0) return '$units×';
    final trimmed = fraction.toString().padLeft(6, '0').replaceFirst(RegExp(r'0+$'), '');
    return '$units.$trimmed×';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Preset &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          durationMs == other.durationMs &&
          multiplierMicros == other.multiplierMicros &&
          action == other.action;

  @override
  int get hashCode => Object.hash(id, name, durationMs, multiplierMicros, action);
}

/// Whether a preset sets balance to the value or adds to current balance.
enum PresetAction {
  /// Set the balance to exactly this duration.
  set('Set balance'),

  /// Add this duration to the current balance.
  add('Add to balance');

  const PresetAction(this.label);
  final String label;
}

/// Default presets included with a fresh install.
const List<Preset> defaultPresets = <Preset>[
  Preset(
    id: 'preset-5min',
    name: '5 min',
    durationMs: 5 * 60 * 1000,
    multiplierMicros: 1000000,
    action: PresetAction.add,
  ),
  Preset(
    id: 'preset-15min',
    name: '15 min',
    durationMs: 15 * 60 * 1000,
    multiplierMicros: 1000000,
    action: PresetAction.add,
  ),
 Preset(
    id: 'preset-30min',
    name: '30 min',
    durationMs: 30 * 60 * 1000,
    multiplierMicros: 1000000,
    action: PresetAction.add,
  ),
  Preset(
    id: 'preset-1hr',
    name: '1 hr',
    durationMs: 60 * 60 * 1000,
    multiplierMicros: 1000000,
    action: PresetAction.add,
  ),
];