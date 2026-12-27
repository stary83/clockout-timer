import 'package:material_ui/material_ui.dart';

import '../data/appearance_store.dart';
import '../data/local_appearance_repository.dart';
import '../data/preset_repository.dart';
import '../data/timer_repository.dart';
import '../domain/timer_math.dart';
import '../state/concurrent_timers_controller.dart';
import '../state/timer_controller.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'widgets/adjustment_controls.dart';
import 'widgets/balance_display.dart';
import 'widgets/concurrent_timers_panel.dart';
import 'widgets/mode_controls.dart';
import 'widgets/multiplier_controls.dart';
import 'widgets/presets_sheet.dart';
import 'widgets/settings_sheet.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({
    super.key,
    required this.controller,
    required this.concurrentController,
    required this.appearanceRepository,
    required this.presetRepository,
    required this.onThemeChanged,
    required this.onPaletteChanged,
    required this.onVisualStyleChanged,
  });

  final TimerController controller;
  final ConcurrentTimersController concurrentController;
  final LocalAppearanceRepository appearanceRepository;
  final PresetRepository presetRepository;
  final void Function(AppThemeMode mode) onThemeChanged;
  final void Function(AppPalette palette) onPaletteChanged;
  final void Function(AppVisualStyle style) onVisualStyleChanged;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_syncConcurrentWithMain);
    widget.controller.initialize();
    widget.concurrentController.initialize();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncConcurrentWithMain);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _syncConcurrentWithMain() {
    widget.concurrentController.syncWithMainTimer(widget.controller.isRunning);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      widget.controller.refresh();
      widget.concurrentController.refresh();
    }
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshPermission();
      widget.concurrentController.reload();
    }
  }

  Future<void> _confirmReset(TimerController controller) async {
    final current = formatBalanceMs(controller.balanceMs);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset timer?'),
        content: Text(
          'This sets the main timer to 00:00:00 and pauses it. '
          'The current value ($current) will be discarded. '
          'Concurrent timers and presets are not affected.',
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
    var currentThemeMode = widget.appearanceRepository.themeMode;
    var currentPalette = widget.appearanceRepository.palette;
    var currentVisualStyle = widget.appearanceRepository.visualStyle;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) => SettingsSheet(
            snapshot: controller.view!.snapshot,
            permissionState: controller.permissionState,
            onAlertOptionsChanged: controller.setAlertOptions,
            onOpenNotificationSettings: controller.openNotificationSettings,
            onRequestPermission: controller.requestNotificationPermissionViaUI,
            currentThemeMode: currentThemeMode,
            onThemeChanged: (mode) {
              setSheetState(() => currentThemeMode = mode);
              widget.onThemeChanged(mode);
            },
            currentPalette: currentPalette,
            onPaletteChanged: (palette) {
              setSheetState(() => currentPalette = palette);
              widget.onPaletteChanged(palette);
            },
            currentVisualStyle: currentVisualStyle,
            onVisualStyleChanged: (style) {
              setSheetState(() => currentVisualStyle = style);
              widget.onVisualStyleChanged(style);
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openPresets(TimerController controller) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PresetsSheet(
        repository: widget.presetRepository,
        onApplyPreset: (preset) async {
          await controller.applyPreset(preset);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.controller,
        widget.concurrentController,
      ]),
      builder: (context, _) {
        final controllerArg = widget.controller;
        final view = controllerArg.view;
        if (view == null || !controllerArg.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final isRunning = view.isRunning;
        final denied =
            controllerArg.permissionState == NotificationPermissionState.denied;
        final presets = widget.presetRepository.customPresets;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Clockout Timer'),
            actions: <Widget>[
              IconButton(
                onPressed: () => _openPresets(controllerArg),
                tooltip: 'Presets',
                icon: const Icon(Icons.bookmarks_outlined),
              ),
              IconButton(
                onPressed: () => _openSettings(controllerArg),
                tooltip: 'Alerts & appearance',
                icon: const Icon(Icons.settings_outlined),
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
                    mode: view.mode,
                  ),
                  const SizedBox(height: 16),
                  ModeControls(
                    mode: view.mode,
                    onChanged: controllerArg.setMode,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: FilledButton.icon(
                            key: const ValueKey<String>('start-pause-button'),
                            onPressed: controllerArg.toggleStartPause,
                            icon: Icon(
                              isRunning
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(isRunning ? 'Pause' : 'Start'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: OutlinedButton.icon(
                          key: const ValueKey<String>('reset-button'),
                          onPressed: () => _confirmReset(controllerArg),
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
                            Icon(
                              Icons.notifications_off_outlined,
                              color: theme.colorScheme.onErrorContainer,
                            ),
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
                              onPressed: controllerArg
                                  .requestNotificationPermissionViaUI,
                              child: const Text('Enable'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (controllerArg.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      controllerArg.errorMessage!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ConcurrentTimersPanel(
                    controller: widget.concurrentController,
                  ),
                  const SizedBox(height: 24),
                  if (presets.isNotEmpty) ...<Widget>[
                    Text('Presets', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final preset in presets)
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: FilledButton.tonal(
                              key: ValueKey<String>('preset-${preset.id}'),
                              onPressed: () => _openPresets(controllerArg),
                              child: Text(
                                preset.action.name == 'add'
                                    ? '+${preset.formattedDuration}'
                                    : 'Set ${preset.formattedDuration}',
                              ),
                            ),
                          ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: OutlinedButton.icon(
                            onPressed: () => _openPresets(controllerArg),
                            icon: const Icon(
                              Icons.manage_search_rounded,
                              size: 18,
                            ),
                            label: const Text('Manage'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                  AdjustmentControls(onAdjust: controllerArg.adjust),
                  const SizedBox(height: 24),
                  MultiplierControls(
                    multiplierMicros: view.multiplierMicros,
                    onChanged: controllerArg.setMultiplier,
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
