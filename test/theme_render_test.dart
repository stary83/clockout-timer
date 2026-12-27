import 'package:clockout_timer/theme/app_palette.dart';
import 'package:clockout_timer/ui/widgets/theme_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_clock.dart';
import 'helpers/widget_harness.dart';

void main() {
  testWidgets('main screens, sheets and dialogs render in every palette', (
    tester,
  ) async {
    for (final palette in AppPalette.values) {
      for (final brightness in Brightness.values) {
        final harness = WidgetHarness(clock: FakeClock());
        SharedPreferences.setMockInitialValues(<String, Object>{
          'clockout_timer_theme_mode': brightness == Brightness.dark ? 2 : 1,
          'clockout_timer_theme_palette': palette.id,
        });
        // Replace the previous app tree so the new preferences are read in
        // initState for this palette.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await harness.pump(tester);

        final scheme = palette.colorScheme(brightness);
        final context = tester.element(find.byType(Scaffold).first);
        final theme = Theme.of(context);
        expect(theme.brightness, brightness);
        expect(theme.colorScheme.primary, scheme.primary);
        expect(theme.scaffoldBackgroundColor, scheme.surface);
        expect(find.text('00:00:00'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Reset dialog follows the selected palette.
        await harness.tapFinder(
          tester,
          find.byKey(const ValueKey<String>('reset-button')),
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        final dialogContext = tester.element(find.byType(AlertDialog));
        expect(
          Theme.of(dialogContext).dialogTheme.backgroundColor,
          scheme.surfaceContainerHigh,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Presets sheet (empty state) follows the palette.
        await harness.tapFinder(tester, find.byTooltip('Presets'));
        expect(find.text('Presets'), findsWidgets);
        final sheetContext = tester.element(find.byType(BottomSheet).last);
        expect(
          Theme.of(sheetContext).bottomSheetTheme.backgroundColor,
          scheme.surfaceContainerLow,
        );
        await tester.tapAt(const Offset(10, 20));
        await tester.pumpAndSettle();

        // Settings sheet with palette previews follows the palette too.
        await harness.tapFinder(tester, find.byTooltip('Alerts & appearance'));
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.byType(ThemePaletteCard), findsWidgets);
        final card = tester.widget<ThemePaletteCard>(
          find.byKey(ValueKey<String>('theme-palette-${palette.id}')),
        );
        expect(card.selected, isTrue);
        expect(card.brightness, brightness);
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(10, 20));
        await tester.pumpAndSettle();
      }
    }
  });
}
