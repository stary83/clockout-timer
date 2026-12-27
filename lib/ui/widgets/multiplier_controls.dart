import 'package:material_ui/material_ui.dart';

import '../../domain/timer_math.dart';

/// Human-readable explanation of the selected multiplier.
String multiplierExplanation(int micros) {
  if (micros == 500000) {
    return 'At 0.5×, the balance changes by 1 balance-second per 2 real '
        'seconds while running.';
  }
  if (micros == 1000000) {
    return 'At 1×, the balance changes by 1 balance-second per real second '
        'while running.';
  }
  final rate = formatMultiplier(micros).replaceAll('×', '');
  return 'At $rate, the balance changes by $rate balance-seconds per real '
      'second while running.';
}

class MultiplierControls extends StatelessWidget {
  const MultiplierControls({
    super.key,
    required this.multiplierMicros,
    required this.onChanged,
  });

  final int multiplierMicros;
  final Future<void> Function(int micros) onChanged;

  Future<void> _openCustomDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: multiplierPresets.contains(multiplierMicros)
          ? ''
          : formatMultiplier(multiplierMicros).replaceAll('×', ''),
    );
    var error = '';

    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Custom rate'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Multiplier (0.1 to 10)',
                  helperText: 'Up to 3 decimal places, e.g. 1.5',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
                onSubmitted: (_) {},
              ),
              if (error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Changing the rate settles elapsed time at the old rate '
                'first, so previous time is never recalculated.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = parseMultiplier(controller.text);
                if (parsed == null) {
                  setState(
                    () => error = 'Enter a number from 0.1 to 10 with at most 3 decimals.',
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(parsed);
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (result != null) await onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPreset = multiplierPresets.contains(multiplierMicros);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Rate', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final preset in multiplierPresets)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: ChoiceChip(
                  label: Text(formatMultiplier(preset)),
                  selected: multiplierMicros == preset,
                  onSelected: (_) => onChanged(preset),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: ChoiceChip(
                label: const Text('Custom'),
                selected: !isPreset,
                onSelected: (_) => _openCustomDialog(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${multiplierExplanation(multiplierMicros)} '
          'For negative time, the same rate controls how quickly the '
          'negative balance grows.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
