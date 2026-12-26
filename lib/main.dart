import 'package:material_ui/material_ui.dart';

import 'data/appearance_store.dart';
import 'data/local_appearance_repository.dart';
import 'data/platform_components.dart';
import 'data/preset_repository.dart';
import 'state/concurrent_timers_controller.dart';
import 'state/timer_controller.dart';
import 'ui/timer_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final components = await createPlatformTimerComponents();
  runApp(
    ClockoutTimerApp(
      controller: TimerController(
        repository: components.repository,
        alertNotifier: components.alertNotifier,
      ),
      concurrentController: ConcurrentTimersController(
        repository: components.concurrentTimerRepository,
        clock: components.clock,
      ),
      appearanceRepository: components.appearanceRepository,
      presetRepository: components.presetRepository,
    ),
  );
}

class ClockoutTimerApp extends StatefulWidget {
  const ClockoutTimerApp({
    super.key,
    required this.controller,
    required this.concurrentController,
    required this.appearanceRepository,
    required this.presetRepository,
  });

  final TimerController controller;
  final ConcurrentTimersController concurrentController;
  final LocalAppearanceRepository appearanceRepository;
  final PresetRepository presetRepository;

  @override
  State<ClockoutTimerApp> createState() => _ClockoutTimerAppState();
}

class _ClockoutTimerAppState extends State<ClockoutTimerApp> {
  late AppThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.appearanceRepository.themeMode;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clockout Timer',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode.toThemeMode(),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
      ),
      home: Builder(
        builder: (context) => TimerScreen(
          controller: widget.controller,
          concurrentController: widget.concurrentController,
          appearanceRepository: widget.appearanceRepository,
          presetRepository: widget.presetRepository,
          onThemeChanged: (mode) {
            setState(() {
              _themeMode = mode;
              widget.appearanceRepository.setThemeMode(mode);
            });
          },
        ),
      ),
    );
  }
}

extension on AppThemeMode {
  ThemeMode toThemeMode() => switch (this) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };
}
