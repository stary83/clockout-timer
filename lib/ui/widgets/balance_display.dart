import 'package:material_ui/material_ui.dart';

import '../../domain/timer_math.dart';
import '../../domain/timer_state.dart';

/// Speaks the balance naturally for screen readers.
String semanticBalanceLabel(int balanceMs) {
  final totalSeconds = balanceMs.abs() ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final parts = <String>[];
  if (hours > 0) parts.add('$hours ${hours == 1 ? 'hour' : 'hours'}');
  if (minutes > 0) parts.add('$minutes ${minutes == 1 ? 'minute' : 'minutes'}');
  if (seconds > 0 || parts.isEmpty) {
    parts.add('$seconds ${seconds == 1 ? 'second' : 'seconds'}');
  }
  final label = 'balance $totalSeconds seconds, ${parts.join(', ')}';
  return balanceMs < 0 ? 'Negative $label' : label;
}

/// Large Clock-inspired balance display with a simple progress ring showing
/// how much of the balance at the last anchor has been consumed.
class BalanceDisplay extends StatelessWidget {
  const BalanceDisplay({
    super.key,
    required this.balanceMs,
    required this.anchorBalanceMs,
    required this.isRunning,
    required this.multiplierLabel,
    required this.mode,
  });

  final int balanceMs;
  final int anchorBalanceMs;
  final bool isRunning;
  final String multiplierLabel;
  final TimerMode mode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isNegative = balanceMs < 0;
    final formatted = formatBalanceMs(balanceMs);

    // Progress toward zero relative to the balance at the anchor. Once below
    // zero the ring is full and switches to the negative accent color.
    // Count-up mode has no target, so the ring stays empty.
    final double progress;
    if (mode == TimerMode.countup) {
      progress = 0.0;
    } else if (anchorBalanceMs <= 0) {
      progress = balanceMs < 0 ? 1.0 : 0.0;
    } else {
      progress = ((anchorBalanceMs - balanceMs) / anchorBalanceMs).clamp(
        0.0,
        1.0,
      );
    }
    final ringColor = isNegative ? colorScheme.error : colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isRunning ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 18,
                  color: isRunning ? colorScheme.primary : colorScheme.outline,
                ),
                const SizedBox(width: 6),
                Text(
                  isRunning ? 'Running' : 'Paused',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isRunning
                        ? colorScheme.primary
                        : colorScheme.outline,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Text(
              mode.label,
              key: const ValueKey<String>('mode-label'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'Rate $multiplierLabel',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label: semanticBalanceLabel(balanceMs),
          child: SizedBox(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 10,
                      backgroundColor: colorScheme.surfaceContainerHigh,
                      color: ringColor,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatted,
                    key: const ValueKey<String>('balance-text'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontSize: 76,
                      fontWeight: FontWeight.w300,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: isNegative
                          ? colorScheme.error
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: isNegative && mode == TimerMode.countdown
              ? Row(
                  key: const ValueKey<String>('negative-label'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: colorScheme.error,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Past clock-out time',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              : const SizedBox(height: 24),
        ),
      ],
    );
  }
}
