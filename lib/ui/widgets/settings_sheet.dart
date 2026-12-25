import 'package:material_ui/material_ui.dart';

import '../../data/appearance_store.dart';
import '../../data/timer_repository.dart';
import '../../domain/timer_state.dart';

/// Alert and notification settings sheet with appearance options.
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
  });

  final TimerSnapshot snapshot;
  final NotificationPermissionState permissionState;
  final Future<void> Function({bool? sound, bool? vibration})
      onAlertOptionsChanged;
  final Future<void> Function() onOpenNotificationSettings;
  final Future<void> Function() onRequestPermission;
  final AppThemeMode currentThemeMode;
  final void Function(AppThemeMode mode) onThemeChanged;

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
                      label: Text(mode.label),
                      selected: currentThemeMode == mode,
                      onSelected: (_) => onThemeChanged(mode),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Alerts & notifications',
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Zero-crossing alert sound'),
                subtitle:
                    const Text('Play a sound when passing below zero'),
                value: snapshot.alertSoundEnabled,
                onChanged: (value) =>
                    onAlertOptionsChanged(sound: value),
              ),
              SwitchListTile(
                title: const Text('Zero-crossing alert vibration'),
                subtitle:
                    const Text('Vibrate when passing below zero'),
                value: snapshot.alertVibrationEnabled,
                onChanged: (value) =>
                    onAlertOptionsChanged(vibration: value),
              ),
              const Divider(),
              if (permissionState == NotificationPermissionState.denied) ...<Widget>[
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