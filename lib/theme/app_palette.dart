import 'package:material_ui/material_ui.dart';

/// Selectable color palettes. Every palette has a tuned light and dark
/// [ColorScheme] generated from its seed color and scheme variant.
///
/// The order of this enum is not used for persistence. Storage uses [id], so
/// new palettes can be added without breaking saved preferences.
enum AppPalette {
  teal(
    id: 'teal',
    label: 'Teal',
    description: 'Calm teal with balanced, soft surfaces. The default theme.',
    seedColor: Color(0xFF009688),
    variant: DynamicSchemeVariant.tonalSpot,
  ),
  indigo(
    id: 'indigo',
    label: 'Indigo',
    description: 'Deep blue with crisp, high-chroma accents.',
    seedColor: Color(0xFF3F51B5),
    variant: DynamicSchemeVariant.fidelity,
  ),
  ember(
    id: 'ember',
    label: 'Ember',
    description: 'Warm orange with vivid, energetic highlights.',
    seedColor: Color(0xFFE05A2B),
    variant: DynamicSchemeVariant.vibrant,
  ),
  rose(
    id: 'rose',
    label: 'Rose',
    description: 'Soft pink with expressive secondary tones.',
    seedColor: Color(0xFFD81B60),
    variant: DynamicSchemeVariant.expressive,
  ),
  violet(
    id: 'violet',
    label: 'Violet',
    description: 'Rich violet with content-matched tonal surfaces.',
    seedColor: Color(0xFF7C4DFF),
    variant: DynamicSchemeVariant.content,
  ),
  forest(
    id: 'forest',
    label: 'Forest',
    description: 'Natural green with grounded, reliable contrast.',
    seedColor: Color(0xFF2E7D32),
    variant: DynamicSchemeVariant.fidelity,
  ),
  slate(
    id: 'slate',
    label: 'Slate',
    description: 'Low-chroma blue-gray for a quiet, neutral look.',
    seedColor: Color(0xFF546E7A),
    variant: DynamicSchemeVariant.neutral,
  );

  const AppPalette({
    required this.id,
    required this.label,
    required this.description,
    required this.seedColor,
    required this.variant,
  });

  /// Stable identifier stored in local preferences.
  final String id;

  /// Human-readable palette name.
  final String label;

  /// Short description shown in the appearance settings.
  final String description;

  /// Seed color used to generate the Material 3 color scheme.
  final Color seedColor;

  /// Material 3 scheme variant that controls how the seed colors are used.
  final DynamicSchemeVariant variant;

  /// The default palette for new installs and unknown stored values.
  static const AppPalette fallback = AppPalette.teal;

  /// Resolves a stored [id], falling back to [fallback] when unknown.
  static AppPalette fromId(String? id) {
    for (final palette in AppPalette.values) {
      if (palette.id == id) return palette;
    }
    return fallback;
  }

  /// Full Material 3 color scheme for [brightness].
  ColorScheme colorScheme(Brightness brightness) => ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: brightness,
    dynamicSchemeVariant: variant,
  );
}
