import 'package:material_ui/material_ui.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_theme.dart';

/// A selectable palette preview card for Appearance settings. The preview is
/// built with the real [buildAppTheme] output, so it shows the true light or
/// dark colors and the selected visual style before the user commits.
class ThemePaletteCard extends StatelessWidget {
  const ThemePaletteCard({
    super.key,
    required this.palette,
    required this.selected,
    required this.brightness,
    required this.visualStyle,
    required this.onTap,
  });

  final AppPalette palette;
  final bool selected;
  final Brightness brightness;
  final AppVisualStyle visualStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final previewTheme = buildAppTheme(
      palette: palette,
      brightness: brightness,
      style: visualStyle,
    );
    final borderColor = selected ? scheme.primary : scheme.outlineVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: '${palette.label} palette',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 108,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: borderColor,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Theme(
                    data: previewTheme,
                    child: Material(
                      color: previewTheme.colorScheme.surface,
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: _PalettePreview(style: visualStyle),
                          ),
                          if (selected)
                            Positioned(
                              top: 5,
                              right: 5,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: scheme.onPrimary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                palette.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Miniature timer screen rendered with a theme's actual colors and shapes.
class _PalettePreview extends StatelessWidget {
  const _PalettePreview({required this.style});

  final AppVisualStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = style == AppVisualStyle.rounded ? 10.0 : 5.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 16,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 24,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
          SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: 0.68,
                    strokeWidth: 4.5,
                    backgroundColor: scheme.surfaceContainerHigh,
                    color: scheme.primary,
                    strokeCap: StrokeCap.round,
                  ),
                ),
                Text(
                  '12:34',
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(radius),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                ),
              ),
            ],
          ),
          Container(
            height: 12,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: scheme.outlineVariant),
            ),
          ),
        ],
      ),
    );
  }
}
