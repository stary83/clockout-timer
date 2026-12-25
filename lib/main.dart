import 'package:material_ui/material_ui.dart';

import 'data/platform_components.dart';
import 'state/timer_controller.dart';
import 'ui/timer_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final components = await createPlatformTimerComponents();
  runApp(ClockoutTimerApp(controller: TimerController(
    repository: components.repository,
    alertNotifier: components.alertNotifier,
  )));
}

class ClockoutTimerApp extends StatelessWidget {
  const ClockoutTimerApp({super.key, required this.controller});

  final TimerController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clockout Timer',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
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
      home: TimerScreen(controller: controller),
    );
  }
}
