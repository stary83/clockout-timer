import 'package:material_ui/material_ui.dart';

import '../../data/preset.dart';

/// A dialog for creating or editing a preset.
class PresetEditor extends StatefulWidget {
  const PresetEditor({
    super.key,
    required this.onSaved,
    this.initialPreset,
  });

  final void Function(Preset preset) onSaved;
  final Preset? initialPreset;

  @override
  State<PresetEditor> createState() => _PresetEditorState();
}

class _PresetEditorState extends State<PresetEditor> {
  late final TextEditingController _nameController;
  late final TextEditingController _durationHourController;
  late final TextEditingController _durationMinController;
  late final TextEditingController _durationSecController;
  bool _isAdd = true;

  @override
  void initState() {
    super.initState();
    final preset = widget.initialPreset;
    _nameController = TextEditingController(text: preset?.name ?? '');

    final totalSeconds = (preset?.durationMs ?? 0).abs() ~/ 1000;
    _durationHourController = TextEditingController(
      text: (totalSeconds ~/ 3600).toString(),
    );
    _durationMinController = TextEditingController(
      text: ((totalSeconds ~/ 60) % 60).toString(),
    );
    _durationSecController = TextEditingController(
      text: (totalSeconds % 60).toString(),
    );
    _isAdd = preset?.action == PresetAction.add;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _durationHourController.dispose();
    _durationMinController.dispose();
    _durationSecController.dispose();
    super.dispose();
  }

  String _validateAndSave() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return 'Name is required';

    final hours = int.tryParse(_durationHourController.text) ?? 0;
    final minutes = int.tryParse(_durationMinController.text) ?? 0;
    final seconds = int.tryParse(_durationSecController.text) ?? 0;
    final durationMs = (hours * 3600 + minutes * 60 + seconds) * 1000;
    if (durationMs <= 0) return 'Duration must be greater than zero';

    // Multiplier is always 1x (1000000 micros) - removed from UI
    final multiplierMicros = 1000000;

    final existing = widget.initialPreset;
    final preset = Preset(
      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      durationMs: durationMs,
      multiplierMicros: multiplierMicros,
      action: _isAdd ? PresetAction.add : PresetAction.set,
    );

    widget.onSaved(preset);
    return '';
  }

  void _save() {
    final error = _validateAndSave();
    if (error.isNotEmpty) {
      // Show error in dialog since ScaffoldMessenger may not be available
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Error'),
          content: Text(error),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialPreset != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit preset' : 'New preset'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            const Text('Duration'),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _durationHourController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Hours',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _durationMinController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Minutes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _durationSecController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Seconds',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Action'),
            const SizedBox(height: 8),
            RadioListTile<PresetAction>(
              title: const Text('Add to time'),
              value: PresetAction.add,
              groupValue: _isAdd ? PresetAction.add : PresetAction.set,
              onChanged: (value) {
                if (value != null) {
                  setState(() => _isAdd = value == PresetAction.add);
                }
              },
            ),
            RadioListTile<PresetAction>(
              title: const Text('Set time to this value'),
              value: PresetAction.set,
              groupValue: _isAdd ? PresetAction.add : PresetAction.set,
              onChanged: (value) {
                if (value != null) {
                  setState(() => _isAdd = value == PresetAction.add);
                }
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}