# Themes and Appearance

Clockout Timer uses a centralized theme system in `lib/theme/`. All widgets
take colors and shapes from `Theme.of(context)`; the only direct colors in the
app are the seed colors in `lib/theme/app_palette.dart`.

## What you can choose

Open **Settings (gear icon) → Appearance**. Three preferences work together:

1. **Theme** — `System`, `Light` or `Dark` (unchanged from earlier versions).
2. **Color palette** — seven Material 3 palettes, each with its own light and
   dark color scheme:

   | Palette | Look |
   | --- | --- |
   | **Teal** (default) | Calm teal with balanced, soft surfaces |
   | **Indigo** | Deep blue with crisp, high-chroma accents |
   | **Ember** | Warm orange with vivid highlights |
   | **Rose** | Soft pink with expressive secondary tones |
   | **Violet** | Rich violet with content-matched tonal surfaces |
   | **Forest** | Natural green with grounded contrast |
   | **Slate** | Low-chroma blue-gray for a quiet, neutral look |

3. **Design style** — `Rounded` (default, soft corners) or `Crisp` (tighter
   corners and a more structured look).

Each palette card shows a live miniature preview built with the same theme
function the app uses, in the current light/dark brightness and design style.
The selection applies immediately while the sheet stays open. No restart is
needed.

The palette and style change more than an accent color. Each palette generates
a full Material 3 color scheme, and the app theme also configures component
themes for:

- App bar, scaffold and cards
- Dialogs and modal bottom sheets
- Filled, outlined and text buttons, plus icon buttons
- Text fields (filled, outlined, focused and error states)
- Chips, switches, radio buttons and list tiles
- Dividers, snackbars, progress indicators and splash/highlight colors

## Where preferences are stored

Stored locally with `shared_preferences` by
`lib/data/local_appearance_repository.dart`:

| Key | Type | Values | Default |
| --- | --- | --- | --- |
| `clockout_timer_theme_mode` | int | `0` System, `1` Light, `2` Dark | `0` |
| `clockout_timer_theme_palette` | string | palette `id` (`teal`, `indigo`, `ember`, `rose`, `violet`, `forest`, `slate`) | `teal` |
| `clockout_timer_design_style` | string | `rounded`, `crisp` | `rounded` |

Existing installs keep their saved theme mode. If a palette or style key is
missing or contains an unknown value, the app falls back to Teal or Rounded.
Stored palette and style values use stable string IDs, not list positions, so
new options can be added safely.

## Source files

| File | Purpose |
| --- | --- |
| `lib/theme/app_palette.dart` | Palette definitions: id, label, description, seed color and Material 3 scheme variant; `AppPalette.fromId` fallback. |
| `lib/theme/app_theme.dart` | `AppVisualStyle`, `buildAppTheme` and all component themes. |
| `lib/data/local_appearance_repository.dart` | Local persistence for theme mode, palette and style. |
| `lib/main.dart` | Loads preferences and rebuilds `MaterialApp` when they change. |
| `lib/ui/widgets/theme_preview.dart` | Palette preview cards used in the Appearance settings. |
| `lib/ui/widgets/settings_sheet.dart` | Appearance and alerts UI. |
| `lib/ui/timer_screen.dart` | Passes appearance callbacks and keeps the open sheet in sync. |

The timer engine, persistence and notification behavior are independent of the
theme. Changing appearance does not touch timer state.

## Adding a palette or style

1. Add an enum value with a new unique `id`, `label`, `description`,
   `seedColor` and (for palettes) `DynamicSchemeVariant` in
   `lib/theme/app_palette.dart`.
2. Do not rename or reorder persisted IDs. Adding a value is safe.
3. Add a test entry or rely on the existing loops in
   `test/theme_system_test.dart`, `test/balance_display_test.dart` and
   `test/theme_render_test.dart`, which cover every palette, style and
   brightness.

## Notification colors

The Android notification is native and does not read Flutter theme settings.
It follows the Android system light/dark mode with its own colors in
`android/app/src/main/res/values/colors.xml` and
`values-night/colors.xml`. See [notifications.md](notifications.md).
