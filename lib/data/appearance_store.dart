/// Theme mode preference for appearance settings.
enum AppThemeMode {
  system,
  light,
  dark;

  static const labels = <String>['System', 'Light', 'Dark'];

  String get label => labels[index];
}
