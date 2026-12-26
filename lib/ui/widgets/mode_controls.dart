import 'package:material_ui/material_ui.dart';

import '../../domain/timer_state.dart';

/// Countdown / Count-up selector. The selected mode is shown only through the
/// chip highlight; selecting a mode applies immediately with no dialog and no
/// snackbar.
class ModeControls extends StatelessWidget {
  const ModeControls({super.key, required this.mode, required this.onChanged});

  final TimerMode mode;
  final Future<void> Function(TimerMode mode) onChanged;

  static String explanation(TimerMode mode) => switch (mode) {
    TimerMode.countdown =>
      'Countdown subtracts time at the selected rate and keeps going '
          'below zero.',
    TimerMode.countup => 'Count-up adds time at the selected rate.',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Mode', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final option in TimerMode.values)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: ChoiceChip(
                  key: ValueKey<String>('mode-chip-${option.wireName}'),
                  label: Text(option.label),
                  selected: mode == option,
                  onSelected: (_) {
                    if (mode != option) onChanged(option);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${explanation(mode)} Changing mode keeps the timer running and '
          'keeps the current value.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
