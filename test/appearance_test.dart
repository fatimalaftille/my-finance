import 'package:expense_tracker/theme/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appearance preferences safely parse unknown Firestore values', () {
    expect(DisplayMode.parse('system'), DisplayMode.system);
    expect(DisplayMode.parse('missing'), DisplayMode.dark);
    expect(AccentTheme.parse('royalBlue'), AccentTheme.royalBlue);
    expect(AccentTheme.parse('missing'), AccentTheme.emerald);
  });

  test('all accent themes produce readable light and dark Material themes', () {
    for (final accent in AccentTheme.values) {
      for (final brightness in Brightness.values) {
        final theme = buildFinanceTheme(accent, brightness);
        final colors = theme.extension<FinanceColors>();

        expect(theme.brightness, brightness);
        expect(theme.colorScheme.primary, isNot(theme.colorScheme.surface));
        expect(colors, isNotNull);
        expect(colors!.panel, isNot(colors.panelBorder));
        expect(
          theme.filledButtonTheme.style?.minimumSize?.resolve({})?.width,
          0,
        );
      }
    }
  });

  test('display modes map to Flutter system theme modes', () {
    expect(DisplayMode.light.themeMode, ThemeMode.light);
    expect(DisplayMode.dark.themeMode, ThemeMode.dark);
    expect(DisplayMode.system.themeMode, ThemeMode.system);
  });

  test(
    'appearance changes update immediately before sign-in persistence',
    () async {
      final settings = AppearanceSettings();
      addTearDown(settings.dispose);

      expect(settings.displayMode, DisplayMode.dark);
      expect(settings.accentTheme, AccentTheme.emerald);

      await settings.setDisplayMode(DisplayMode.system);
      await settings.setAccentTheme(AccentTheme.lavender);

      expect(settings.displayMode, DisplayMode.system);
      expect(settings.accentTheme, AccentTheme.lavender);
    },
  );
}
