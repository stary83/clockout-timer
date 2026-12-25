import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Common time presets, in balance minutes.
const List<int> timePresetsMinutes = <int>[5, 15, 30, 60];

String _presetLabel(int minutes) =>
    minutes >= 60 ? '${minutes ~/ 60} hr' : '$minutes min';

/// Add/subtract presets and a custom duration dialog.
class AdjustmentControls extends StatelessWidget {
  const AdjustmentControls({
    super.key,
    required this.onAdjust,
  });

  final Future<void> Function(int deltaMs) onAdjust;

  Future<void> _openCustomDialog(BuildContext context, {required bool add}) async {
    final hoursController = TextEditingController();
    final minutesController = TextEditingController();
    final secondsController = TextEditingController();
    String error = '';

    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(add ? 'Add custom time' : 'Subtract custom time'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: hoursController,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Hours',
                      border: OutlineInputBorder(),
                    ),
                    autofocus: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: minutesController,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Minutes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: secondsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Seconds',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            if (error.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final hours =
                  int.tryParse(hoursController.text.trim()) ?? 0;
              final minutes =
                  int.tryParse(minutesController.text.trim()) ?? 0;
              final seconds = int.tryParse(secondsController.text.trim()) ?? 0;
              if (hours > 99 || minutes > 59 || seconds > 59) {
                error = 'Use 0–99 hours, 0–59 minutes and 0–59 seconds.';
              } else {
                final totalMs =
                    (hours * 3600 + minutes * 60 + seconds) * 1000;
                if (totalMs <= 0) {
                  error = 'Enter a duration greater than zero.';
                } else {
                  Navigator.of(dialogContext).pop(add ? totalMs : -totalMs);
                  return;
                }
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result != null) await onAdjust(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Adjust time', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final minutes in timePresetsMinutes)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.tonal(
                  onPressed: () => onAdjust(minutes * 60000),
                  child: Text('+${_presetLabel(minutes)}'),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: OutlinedButton.icon(
                onPressed: () => _openCustomDialog(context, add: true),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Custom add'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final minutes in timePresetsMinutes)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    foregroundColor: theme.colorScheme.onSurface,
                  ),
                  onPressed: () => onAdjust(-minutes * 60000),
                  child: Text('−${_presetLabel(minutes)}'),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: OutlinedButton.icon(
                onPressed: () => _openCustomDialog(context, add: false),
                icon: const Icon(Icons.remove_rounded),
                label: const Text('Custom subtract'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}