import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/concurrent_timers_controller.dart';

/// Compact panel of user-created concurrent count-up timers. Each timer counts
/// at exactly 1× and is fully independent of the main timer and of the other
/// concurrent timers.
class ConcurrentTimersPanel extends StatelessWidget {
  const ConcurrentTimersPanel({super.key, required this.controller});

  final ConcurrentTimersController controller;

  Future<void> _addTimer(BuildContext context) async {
    final nameController = TextEditingController();
    var error = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add concurrent timer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('concurrent-name-field'),
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Turn a timer on to make it start and stop with the main '
                'timer. Concurrent timers count up at 1× and do not use the '
                'main timer mode or rate.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
              key: const ValueKey<String>('concurrent-save-button'),
              onPressed: () {
                final value = nameController.text.trim();
                if (value.isEmpty) {
                  setDialogState(() => error = 'Name is required.');
                  return;
                }
                Navigator.of(dialogContext).pop(value);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (name != null) await controller.add(name);
  }

  Future<void> _editTimer(
    BuildContext context,
    ConcurrentTimerView view,
  ) async {
    final nameController = TextEditingController(text: view.name);
    final totalSeconds = (view.elapsedMs + 999) ~/ 1000;
    final hoursController = TextEditingController(
      text: (totalSeconds ~/ 3600).toString(),
    );
    final minutesController = TextEditingController(
      text: ((totalSeconds ~/ 60) % 60).toString(),
    );
    final secondsController = TextEditingController(
      text: (totalSeconds % 60).toString(),
    );
    var error = '';

    final result = await showDialog<({String name, int elapsedMs})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit timer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  key: const ValueKey<String>('concurrent-edit-name'),
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Elapsed time'),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('concurrent-edit-hours'),
                        controller: hoursController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Hours',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('concurrent-edit-minutes'),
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('concurrent-edit-seconds'),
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
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey<String>('concurrent-edit-save'),
              onPressed: () {
                final name = nameController.text.trim();
                final hours = int.tryParse(hoursController.text.trim()) ?? 0;
                final minutes =
                    int.tryParse(minutesController.text.trim()) ?? 0;
                final seconds =
                    int.tryParse(secondsController.text.trim()) ?? 0;
                if (name.isEmpty) {
                  setDialogState(() => error = 'Name is required.');
                  return;
                }
                if (hours > 99 || minutes > 59 || seconds > 59) {
                  setDialogState(
                    () => error =
                        'Use 0–99 hours, 0–59 minutes and 0–59 seconds.',
                  );
                  return;
                }
                final totalMs = (hours * 3600 + minutes * 60 + seconds) * 1000;
                if (totalMs <= 0) {
                  setDialogState(
                    () => error =
                        'Enter a time greater than zero. Use Reset to clear '
                        'accumulated time.',
                  );
                  return;
                }
                Navigator.of(dialogContext)
                    .pop((name: name, elapsedMs: totalMs));
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await controller.update(
        view.id,
        name: result.name,
        elapsedMs: result.elapsedMs,
      );
    }
  }

  Future<void> _confirmReset(
    BuildContext context,
    ConcurrentTimerView view,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset timer?'),
        content: Text(
          'Set "${view.name}" back to 00:00:00? This clears its accumulated '
          'time. Other timers are not affected.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey<String>('concurrent-confirm-reset'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.reset(view.id);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ConcurrentTimerView view,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete timer?'),
        content: Text(
          'Delete "${view.name}"? Its accumulated time will be lost. This '
          'cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey<String>('concurrent-confirm-delete'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.delete(view.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final views = controller.timers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Concurrent timers', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Turn on to start and stop with the main timer. Counts at 1×.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              key: const ValueKey<String>('add-concurrent-timer'),
              onPressed: () => _addTimer(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (controller.errorMessage != null) ...<Widget>[
          Text(
            controller.errorMessage!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        if (!controller.initialized)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          )
        else if (views.isEmpty)
          Text(
            'No concurrent timers yet. Tap Add to create one.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          )
        else
          for (final view in views) _buildTimerCard(theme, context, view),
      ],
    );
  }

  Widget _buildTimerCard(
    ThemeData theme,
    BuildContext context,
    ConcurrentTimerView view,
  ) {
    final colorScheme = theme.colorScheme;
    final stateColor = view.isRunning
        ? colorScheme.primary
        : colorScheme.outline;
    Widget actionButton({
      required Key key,
      required String tooltip,
      required VoidCallback onPressed,
      required IconData icon,
    }) => IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      iconSize: 22,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      icon: Icon(icon),
    );

    return Card(
      key: ValueKey<String>('concurrent-timer-${view.id}'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    view.name,
                    key: ValueKey<String>('concurrent-name-${view.id}'),
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Tooltip(
                  message: 'Start and stop with main timer',
                  child: Switch(
                    key: ValueKey<String>('concurrent-toggle-${view.id}'),
                    value: view.timer.enabled,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (value) => controller.setEnabled(view.id, value),
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.circle, size: 10, color: stateColor),
                          const SizedBox(width: 6),
                          Text(
                            view.isRunning ? 'Active' : 'Inactive',
                            key: ValueKey<String>(
                              'concurrent-state-${view.id}',
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: stateColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        view.formattedElapsed,
                        key: ValueKey<String>('concurrent-elapsed-${view.id}'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                actionButton(
                  key: ValueKey<String>('concurrent-reset-${view.id}'),
                  tooltip: 'Reset',
                  onPressed: () => _confirmReset(context, view),
                  icon: Icons.restart_alt_rounded,
                ),
                actionButton(
                  key: ValueKey<String>('concurrent-edit-${view.id}'),
                  tooltip: 'Rename / edit time',
                  onPressed: () => _editTimer(context, view),
                  icon: Icons.edit_outlined,
                ),
                actionButton(
                  key: ValueKey<String>('concurrent-delete-${view.id}'),
                  tooltip: 'Delete',
                  onPressed: () => _confirmDelete(context, view),
                  icon: Icons.delete_outline_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
