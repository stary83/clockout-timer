import 'package:material_ui/material_ui.dart';

import '../../data/appearance_store.dart';
import '../../data/timer_repository.dart';
import '../../domain/timer_state.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_theme.dart';
import 'theme_preview.dart';

/// Alert and notification settings sheet with the full appearance controls:
/// theme mode, color palette previews and visual style.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.snapshot,
    required this.permissionState,
    required this.onAlertOptionsChanged,
    required this.onOpenNotificationSettings,
    required this.onRequestPermission,
    required this.currentThemeMode,
    required this.onThemeChanged,
    required this.currentPalette,
    required this.onPaletteChanged,
    required this.currentVisualStyle,
    required this.onVisualStyleChanged,
  });

  final TimerSnapshot snapshot;
  final NotificationPermissionState permissionState;
  final Future<void> Function({bool? sound, bool? vibration})
  onAlertOptionsChanged;
  final Future<void> Function() onOpenNotificationSettings;
  final Future<void> Function() onRequestPermission;
  final AppThemeMode currentThemeMode;
  final void Function(AppThemeMode mode) onThemeChanged;
  final AppPalette currentPalette;
  final void Function(AppPalette palette) onPaletteChanged;
  final AppVisualStyle currentVisualStyle;
  final void Function(AppVisualStyle style) onVisualStyleChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Appearance', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text('Theme', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final mode in AppThemeMode.values)
                    ChoiceChip(
                      key: ValueKey<String>('theme-mode-${mode.name}'),
                      label: Text(mode.label),
                      selected: currentThemeMode == mode,
                      onSelected: (_) => onThemeChanged(mode),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Color palette',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    currentPalette.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 136,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final palette in AppPalette.values) ...<Widget>[
                        ThemePaletteCard(
                          key: ValueKey<String>('theme-palette-${palette.id}'),
                          palette: palette,
                          selected: currentPalette == palette,
                          brightness: theme.brightness,
                          visualStyle: currentVisualStyle,
                          onTap: () => onPaletteChanged(palette),
                        ),
                        if (palette != AppPalette.values.last)
                          const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  currentPalette.description,
                  key: ValueKey<String>(
                    'palette-description-${currentPalette.id}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Design style', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final style in AppVisualStyle.values)
                    ChoiceChip(
                      key: ValueKey<String>('design-style-${style.id}'),
                      label: Text(style.label),
                      selected: currentVisualStyle == style,
                      onSelected: (_) => onVisualStyleChanged(style),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                currentVisualStyle.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Alerts & notifications',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Zero-crossing alert sound'),
                subtitle: const Text('Play a sound when passing below zero'),
                value: snapshot.alertSoundEnabled,
                onChanged: (value) => onAlertOptionsChanged(sound: value),
              ),
              SwitchListTile(
                title: const Text('Zero-crossing alert vibration'),
                subtitle: const Text('Vibrate when passing below zero'),
                value: snapshot.alertVibrationEnabled,
                onChanged: (value) => onAlertOptionsChanged(vibration: value),
              ),
              const Divider(),
              if (permissionState ==
                  NotificationPermissionState.denied) ...<Widget>[
                Text(
                  'Notifications are turned off. Ongoing timer controls and '
                  'zero-crossing alerts may be unavailable until you enable '
                  'notifications in system settings.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.tonal(
                      onPressed: onRequestPermission,
                      child: const Text('Enable notifications'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await onOpenNotificationSettings();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text('Notification settings'),
                    ),
                  ],
                ),
              ] else ...<Widget>[
                Text(
                  permissionState == NotificationPermissionState.granted
                      ? 'Notifications are enabled for ongoing timer controls '
                            'and zero-crossing alerts.'
                      : 'Your device does not require a notification permission '
                            'prompt for this app.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    await onOpenNotificationSettings();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Notification settings'),
                ),
                if (permissionState == NotificationPermissionState.notRequired)
                  TextButton(
                    onPressed: onRequestPermission,
                    child: const Text('Enable notifications'),
                  ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
