import 'package:clockout_timer/data/preset.dart';
import 'package:clockout_timer/data/preset_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Preset make(
    String id,
    String name,
    int minutes, {
    PresetAction action = PresetAction.add,
  }) => Preset(
    id: id,
    name: name,
    durationMs: minutes * 60000,
    multiplierMicros: 1000000,
    action: action,
  );

  test('creates, edits, reorders, deletes and persists presets', () async {
    final prefs = await SharedPreferences.getInstance();
    final repo = PresetRepository(prefs);
    expect(repo.allPresets, hasLength(defaultPresets.length));
    expect(repo.customPresets, isEmpty);

    await repo.add(make('a', 'Alpha', 5));
    await repo.add(make('b', 'Beta', 10));
    await repo.add(make('c', 'Gamma', 15, action: PresetAction.set));
    expect(repo.customPresets.map((p) => p.name), ['Alpha', 'Beta', 'Gamma']);

    await repo.update(make('b', 'Beta edited', 20, action: PresetAction.set));
    expect(repo.customPresets[1].name, 'Beta edited');
    expect(repo.customPresets[1].durationMs, 20 * 60000);
    expect(repo.customPresets[1].action, PresetAction.set);

    // Moving item 0 down to final index 2 gives [Beta edited, Gamma, Alpha].
    await repo.reorder(0, 2);
    expect(repo.customPresets.map((p) => p.id), ['b', 'c', 'a']);
    await repo.reorder(2, 0);
    expect(repo.customPresets.map((p) => p.id), ['a', 'b', 'c']);

    // Reload from the same stored preferences.
    final reloaded = PresetRepository(prefs);
    expect(reloaded.customPresets.map((p) => p.name), [
      'Alpha',
      'Beta edited',
      'Gamma',
    ]);
    expect(reloaded.allPresets, hasLength(defaultPresets.length + 3));

    await reloaded.delete('b');
    expect(reloaded.customPresets.map((p) => p.id), ['a', 'c']);
    expect(PresetRepository(prefs).customPresets.map((p) => p.id), ['a', 'c']);

    await reloaded.resetToDefault();
    expect(PresetRepository(prefs).customPresets, isEmpty);
    expect(
      PresetRepository(prefs).allPresets,
      hasLength(defaultPresets.length),
    );
  });

  test(
    'rejects invalid custom preset JSON by falling back to defaults',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('clockout_timer_presets.v1', 'not-json');
      final repo = PresetRepository(prefs);
      expect(repo.customPresets, isEmpty);
      expect(repo.allPresets, hasLength(defaultPresets.length));
    },
  );
}
