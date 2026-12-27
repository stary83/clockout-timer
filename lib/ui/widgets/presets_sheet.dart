import 'package:material_ui/material_ui.dart';

import '../../data/preset.dart';
import '../../data/preset_repository.dart';
import 'preset_editor.dart';

/// Bottom sheet that displays the user's saved presets.
/// Supports reordering, editing, deleting, and applying presets.
class PresetsSheet extends StatefulWidget {
  const PresetsSheet({
    super.key,
    required this.repository,
    required this.onApplyPreset,
  });

  final PresetRepository repository;
  final Future<void> Function(Preset preset) onApplyPreset;

  @override
  State<PresetsSheet> createState() => _PresetsSheetState();
}

class _PresetsSheetState extends State<PresetsSheet> {
  List<Preset> _presets = const [];

  @override
  void initState() {
    super.initState();
    _presets = widget.repository.customPresets;
  }

  Future<void> _refreshPresets() async {
    setState(() {
      _presets = widget.repository.customPresets;
    });
  }

  Future<void> _addPreset() async {
    final created = await showDialog<Preset>(
      context: context,
      builder: (dialogContext) => PresetEditor(
        onSaved: (preset) => Navigator.pop(dialogContext, preset),
      ),
    );
    if (created == null || !mounted) return;
    await widget.repository.add(created);
    await _refreshPresets();
  }

  Future<void> _editPreset(Preset preset) async {
    final updated = await showDialog<Preset>(
      context: context,
      builder: (dialogContext) => PresetEditor(
        onSaved: (p) => Navigator.pop(dialogContext, p),
        initialPreset: preset,
      ),
    );
    if (updated == null || !mounted) return;
    await widget.repository.update(updated);
    await _refreshPresets();
  }

  Future<void> _deletePreset(Preset preset) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete preset?'),
        content: Text('Delete "${preset.name}"? This cannot be undone.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await widget.repository.delete(preset.id);
      await _refreshPresets();
    }
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    await widget.repository.reorder(oldIndex, newIndex);
    await _refreshPresets();
  }

  Future<void> _confirmAndApply(Preset preset) async {
    // Show confirmation dialog before applying
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final actionText = preset.action == PresetAction.add
            ? 'Add ${preset.formattedDuration} to the current balance'
            : 'Set the balance to ${preset.formattedDuration}';
        final rateText = ' at rate ${preset.formattedMultiplier}';
        return AlertDialog(
          title: Text('Apply preset "${preset.name}"?'),
          content: Text(
            'This will $actionText$rateText.\n'
            'Elapsed time will be settled with the current settings '
            'before applying the new value.',
            style: theme.textTheme.bodyMedium,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      final navigator = Navigator.of(context, rootNavigator: true);
      await widget.onApplyPreset(preset);
      if (!mounted) return;
      navigator.pop();
    }
  }

  Future<void> _resetToDefault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset presets?'),
        content: const Text(
          'This will restore the default preset list and remove any custom presets.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await widget.repository.resetToDefault();
      await _refreshPresets();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Draggable handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Title row
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('Presets', style: theme.textTheme.headlineSmall),
                ),
                TextButton(onPressed: _addPreset, child: const Text('Add')),
                IconButton(
                  icon: const Icon(Icons.restart_alt_rounded),
                  tooltip: 'Reset to default',
                  onPressed: _resetToDefault,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_presets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'No custom presets saved.\nTap Add to create one.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                onReorderItem: _reorder,
                buildDefaultDragHandles: false,
                children: [
                  for (var i = 0; i < _presets.length; i++)
                    _buildPresetItem(theme, _presets[i], i),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetItem(ThemeData theme, Preset preset, int index) {
    final isSet = preset.action == PresetAction.set;
    final actionLabel = isSet
        ? 'Set to ${preset.formattedDuration}'
        : 'Add ${preset.formattedDuration}';

    return Card(
      key: ValueKey<String>(preset.id),
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: ListTile(
        leading: Icon(
          isSet ? Icons.timer_off_outlined : Icons.add_circle_outline,
          color: isSet
              ? theme.colorScheme.secondary
              : theme.colorScheme.primary,
          size: 28,
        ),
        title: Text(preset.name, style: theme.textTheme.titleMedium),
        subtitle: Text(
          '$actionLabel at ${preset.formattedMultiplier}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Edit',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => _editPreset(preset),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              tooltip: 'Delete',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => _deletePreset(preset),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: theme.colorScheme.outlineVariant,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
        onTap: () => _confirmAndApply(preset),
      ),
    );
  }
}
