import 'package:clockout_timer/domain/timer_state.dart';
import 'package:clockout_timer/theme/app_palette.dart';
import 'package:clockout_timer/theme/app_theme.dart';
import 'package:clockout_timer/ui/widgets/balance_display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const double _ringStroke = 10;

Future<void> _pumpBalance(
  WidgetTester tester, {
  required int balanceMs,
  double availableWidth = 320,
  AppPalette palette = AppPalette.teal,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(
        palette: palette,
        brightness: brightness,
        style: AppVisualStyle.rounded,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: availableWidth,
            child: BalanceDisplay(
              balanceMs: balanceMs,
              anchorBalanceMs: balanceMs.abs() < 600000 ? balanceMs : balanceMs,
              isRunning: true,
              multiplierLabel: '1×',
              mode: TimerMode.countdown,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Every corner of the painted timer text must sit inside the ring's inner
/// circle, centered on the ring, with visible breathing room.
void _expectTextInsideRing(WidgetTester tester) {
  final ringRect = tester.getRect(
    find.byKey(const ValueKey<String>('balance-ring')),
  );
  final textRect = tester.getRect(
    find.byKey(const ValueKey<String>('balance-text')),
  );

  expect(ringRect.width, ringRect.height);
  final center = ringRect.center;
  final innerRadius = ringRect.width / 2 - _ringStroke;

  for (final corner in <Offset>[
    textRect.topLeft,
    textRect.topRight,
    textRect.bottomLeft,
    textRect.bottomRight,
  ]) {
    final distance = (corner - center).distance;
    expect(
      distance,
      lessThan(innerRadius - 4),
      reason: 'Text corner $corner is too close to the ring inner edge',
    );
  }

  expect(textRect.left, greaterThanOrEqualTo(ringRect.left));
  expect(textRect.right, lessThanOrEqualTo(ringRect.right));
  expect(textRect.top, greaterThanOrEqualTo(ringRect.top));
  expect(textRect.bottom, lessThanOrEqualTo(ringRect.bottom));
  expect(textRect.center.dx, closeTo(center.dx, 1));
  expect(textRect.center.dy, closeTo(center.dy, 1));
}

void main() {
  final values = <String, int>{
    'zero': 0,
    'positive': (5 * 60) * 1000,
    'negative': -(12 * 60 + 34) * 1000,
    'long': ((123 * 3600) + 45 * 60) * 1000,
  };

  for (final entry in values.entries) {
    testWidgets('timer text fits inside the ring for ${entry.key} value', (
      tester,
    ) async {
      await _pumpBalance(tester, balanceMs: entry.value);
      _expectTextInsideRing(tester);
    });
  }

  for (final width in <double>[240, 280, 320, 420]) {
    testWidgets('ring adapts to available width $width', (tester) async {
      await _pumpBalance(
        tester,
        balanceMs: -(99 * 3600 + 59 * 60) * 1000,
        availableWidth: width,
      );
      final ringRect = tester.getRect(
        find.byKey(const ValueKey<String>('balance-ring')),
      );
      expect(ringRect.width, lessThanOrEqualTo(280));
      expect(ringRect.width, lessThanOrEqualTo(width));
      _expectTextInsideRing(tester);
    });
  }

  testWidgets('ring and text stay aligned and themed for every palette', (
    tester,
  ) async {
    for (final palette in AppPalette.values) {
      for (final brightness in Brightness.values) {
        await _pumpBalance(
          tester,
          balanceMs: (8 * 3600 + 30 * 60) * 1000,
          palette: palette,
          brightness: brightness,
        );
        _expectTextInsideRing(tester);
        final progress = tester.widget<CircularProgressIndicator>(
          find.byKey(const ValueKey<String>('balance-ring-progress')),
        );
        expect(progress.color, palette.colorScheme(brightness).primary);
        expect(
          progress.backgroundColor,
          palette.colorScheme(brightness).surfaceContainerHigh,
        );
      }
    }
  });

  testWidgets('negative timer text uses the palette error color', (
    tester,
  ) async {
    await _pumpBalance(
      tester,
      balanceMs: -90000,
      palette: AppPalette.ember,
      brightness: Brightness.dark,
    );
    _expectTextInsideRing(tester);
    final text = tester.widget<Text>(
      find.byKey(const ValueKey<String>('balance-text')),
    );
    expect(
      text.style?.color,
      AppPalette.ember.colorScheme(Brightness.dark).error,
    );
    final progress = tester.widget<CircularProgressIndicator>(
      find.byKey(const ValueKey<String>('balance-ring-progress')),
    );
    expect(progress.color, AppPalette.ember.colorScheme(Brightness.dark).error);
  });
}
