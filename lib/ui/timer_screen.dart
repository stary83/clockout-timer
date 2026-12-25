import 'package:material_ui/material_ui.dart';

import '../data/timer_repository.dart';
import '../domain/timer_math.dart';
import '../state/timer_controller.dart';
import 'widgets/adjustment_controls.dart';
import 'widgets/balance_display.dart';
import 'widgets/multiplier_controls.dart';
import 'widgets/settings_sheet.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key, required this.controller});

  final TimerController controller;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      widget.controller.refresh();
    }
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshPermission();
    }
  }

  Future<void> _confirmReset(TimerController controller) async {
    final current = formatBalanceMs(controller.balanceMs);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset timer?'),
        content: Text(
          'This sets the balance to 00:00:00 and pauses the timer. '
          'The current balance ($current) will be discarded.',
        ),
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
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.reset();
  }

  Future<void> _openSettings(TimerController controller) async {
    if (controller.view == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) => SettingsSheet(
          snapshot: controller.view!.snapshot,
          permissionState: controller.permissionState,
          onAlertOptionsChanged: controller.setAlertOptions,
          onOpenNotificationSettings: controller.openNotificationSettings,
          onRequestPermission: controller.requestNotificationPermissionViaUI,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final view = controller.view;
        if (view == null || !controller.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final isRunning = view.isRunning;
        final denied =
            controller.permissionState == NotificationPermissionState.denied;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Clockout Timer'),
            actions: <Widget>[
              IconButton(
                onPressed: () => _openSettings(controller),
                tooltip: 'Alerts & notifications',
                icon: const Icon(Icons.notifications_outlined),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  BalanceDisplay(
                    balanceMs: view.balanceMs,
                    anchorBalanceMs: view.snapshot.balanceMs,
                    isRunning: isRunning,
                    multiplierLabel: view.formattedMultiplier,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: FilledButton.icon(
                            key: const ValueKey<String>('start-pause-button'),
                            onPressed: controller.toggleStartPause,
                            icon: Icon(isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded),
                            label: Text(isRunning ? 'Pause' : 'Start'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: OutlinedButton.icon(
                          key: const ValueKey<String>('reset-button'),
                          onPressed: () => _confirmReset(controller),
                          icon: const Icon(Icons.restart_alt_rounded),
                          label: const Text('Reset'),
                        ),
                      ),
                    ],
                  ),
                  if (denied) ...<Widget>[
                    const SizedBox(height: 12),
                    Material(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.notifications_off_outlined,
                                color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Notifications are off. Timer controls and '
                                'zero-crossing alerts may be unavailable.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: controller.requestNotificationPermissionViaUI,
                              child: const Text('Enable'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (controller.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      controller.errorMessage!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  AdjustmentControls(onAdjust: controller.adjust),
                  const SizedBox(height: 24),
                  MultiplierControls(
                    multiplierMicros: view.multiplierMicros,
                    onChanged: controller.setMultiplier,
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      'Stored on this device only · No account or network',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
