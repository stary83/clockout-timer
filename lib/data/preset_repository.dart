import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'preset.dart';

/// Local storage for user presets.
class PresetRepository {
  PresetRepository(this._prefs);
  final SharedPreferences _prefs;

  static const String _key = 'clockout_timer_presets.v1';

  /// All saved user presets (not including defaults).
  List<Preset> get customPresets {
    final raw = _prefs.getString(_key);
    if (raw == null) return <Preset>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Preset.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return <Preset>[];
    }
  }

  /// All presets including defaults.
  List<Preset> get allPresets => [
        ...defaultPresets,
        ...customPresets,
      ];

  /// Saves the list of custom presets.
  Future<void> _save(List<Preset> presets) async {
    final json = jsonEncode(presets.map((p) => p.toJson()).toList());
    await _prefs.setString(_key, json);
  }

  /// Adds a new preset (custom preset only).
  Future<void> add(Preset preset) async {
    final list = [...customPresets, preset];
    await _save(list);
  }

  /// Updates an existing preset (by id).
  Future<void> update(Preset preset) async {
    final list = customPresets
        .map((p) => p.id == preset.id ? preset : p)
        .toList();
    await _save(list);
  }

  /// Deletes a preset by id.
  Future<void> delete(String id) async {
    final list = customPresets.where((p) => p.id != id).toList();
    await _save(list);
  }

  /// Moves a preset to a new position (for reordering).
  Future<void> reorder(int oldIndex, int newIndex) async {
    final list = [...customPresets];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    await _save(list);
  }

  /// Resets presets to the default set (clears custom presets).
  Future<void> resetToDefault() async {
    await _save(<Preset>[]);
  }
}