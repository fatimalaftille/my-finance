import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../firebase.dart';

enum DisplayMode {
  light('Light Mode'),
  dark('Dark Mode'),
  system('System Default');

  const DisplayMode(this.label);

  final String label;

  ThemeMode get themeMode => switch (this) {
    DisplayMode.light => ThemeMode.light,
    DisplayMode.dark => ThemeMode.dark,
    DisplayMode.system => ThemeMode.system,
  };

  static DisplayMode parse(Object? value) => DisplayMode.values.firstWhere(
    (mode) => mode.name == value,
    orElse: () => DisplayMode.dark,
  );
}

enum AccentTheme {
  freshMint('Fresh Mint', Color(0xFF087F5B)),
  royalBlue('Royal Blue', Color(0xFF2563EB)),
  sunsetOrange('Sunset Orange', Color(0xFFC65D11)),
  lavender('Lavender', Color(0xFF7C3AED)),
  emerald('Emerald', Color(0xFF00B98B));

  const AccentTheme(this.label, this.previewColor);

  final String label;
  final Color previewColor;

  static AccentTheme parse(Object? value) => AccentTheme.values.firstWhere(
    (accent) => accent.name == value,
    orElse: () => AccentTheme.emerald,
  );
}

class AppearanceSettings extends ChangeNotifier {
  AppearanceSettings();

  late final FirebaseFirestore _database = FirebaseServices.firestore;
  String? _userId;
  int _loadVersion = 0;
  int _preferenceVersion = 0;
  Future<void>? _loadFuture;
  Future<void> _writeQueue = Future<void>.value();
  DisplayMode displayMode = DisplayMode.dark;
  AccentTheme accentTheme = AccentTheme.emerald;
  bool isLoading = false;
  String? loadError;
  String? saveError;

  Future<void> loadForUser(String? userId) {
    if (_userId == userId) return _loadFuture ?? Future<void>.value();
    _userId = userId;
    final version = ++_loadVersion;
    final preferenceVersion = _preferenceVersion;
    displayMode = DisplayMode.dark;
    accentTheme = AccentTheme.emerald;
    loadError = null;
    saveError = null;
    isLoading = userId != null;
    notifyListeners();
    if (userId == null) {
      return _loadFuture = Future<void>.value();
    }

    return _loadFuture = _loadPreferences(userId, version, preferenceVersion);
  }

  Future<void> _loadPreferences(
    String userId,
    int version,
    int preferenceVersion,
  ) async {
    try {
      final snapshot = await _database.collection('users').doc(userId).get();
      if (version != _loadVersion) return;
      final data = snapshot.data();
      if (preferenceVersion == _preferenceVersion) {
        displayMode = DisplayMode.parse(data?['appearanceMode']);
        accentTheme = AccentTheme.parse(data?['accentTheme']);
      }
    } catch (error) {
      if (version != _loadVersion) return;
      loadError = 'Could not load appearance preferences. Using defaults.';
    } finally {
      if (version == _loadVersion) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setDisplayMode(DisplayMode value) async {
    if (displayMode == value) return;
    displayMode = value;
    loadError = null;
    _preferenceVersion++;
    await _save();
  }

  Future<void> setAccentTheme(AccentTheme value) async {
    if (accentTheme == value) return;
    accentTheme = value;
    loadError = null;
    _preferenceVersion++;
    await _save();
  }

  Future<void> _save() {
    final userId = _userId;
    saveError = null;
    notifyListeners();
    if (userId == null) return Future<void>.value();

    final mode = displayMode.name;
    final accent = accentTheme.name;
    _writeQueue = _writeQueue.then((_) async {
      try {
        await _database.collection('users').doc(userId).set({
          'appearanceMode': mode,
          'accentTheme': accent,
        }, SetOptions(merge: true));
        if (_userId == userId) saveError = null;
      } catch (error) {
        if (_userId == userId) {
          saveError = 'Preview applied, but preferences could not be saved.';
        }
      }
      if (_userId == userId) notifyListeners();
    });
    return _writeQueue;
  }

  void reportLoadError(Object error) {
    loadError = 'Could not load appearance preferences. Using defaults.';
    isLoading = false;
    notifyListeners();
  }
}

@immutable
class FinanceColors extends ThemeExtension<FinanceColors> {
  const FinanceColors({
    required this.panel,
    required this.panelBorder,
    required this.mutedText,
    required this.subtleText,
    required this.positive,
    required this.warning,
    required this.negative,
    required this.navigation,
    required this.selectedNavigation,
  });

  final Color panel;
  final Color panelBorder;
  final Color mutedText;
  final Color subtleText;
  final Color positive;
  final Color warning;
  final Color negative;
  final Color navigation;
  final Color selectedNavigation;

  @override
  FinanceColors copyWith({
    Color? panel,
    Color? panelBorder,
    Color? mutedText,
    Color? subtleText,
    Color? positive,
    Color? warning,
    Color? negative,
    Color? navigation,
    Color? selectedNavigation,
  }) => FinanceColors(
    panel: panel ?? this.panel,
    panelBorder: panelBorder ?? this.panelBorder,
    mutedText: mutedText ?? this.mutedText,
    subtleText: subtleText ?? this.subtleText,
    positive: positive ?? this.positive,
    warning: warning ?? this.warning,
    negative: negative ?? this.negative,
    navigation: navigation ?? this.navigation,
    selectedNavigation: selectedNavigation ?? this.selectedNavigation,
  );

  @override
  FinanceColors lerp(ThemeExtension<FinanceColors>? other, double t) {
    if (other is! FinanceColors) return this;
    return FinanceColors(
      panel: Color.lerp(panel, other.panel, t)!,
      panelBorder: Color.lerp(panelBorder, other.panelBorder, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      subtleText: Color.lerp(subtleText, other.subtleText, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      navigation: Color.lerp(navigation, other.navigation, t)!,
      selectedNavigation: Color.lerp(
        selectedNavigation,
        other.selectedNavigation,
        t,
      )!,
    );
  }
}

extension FinanceThemeContext on BuildContext {
  FinanceColors get financeColors => Theme.of(this).extension<FinanceColors>()!;
}

ThemeData buildFinanceTheme(AccentTheme accent, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final accentColor = dark
      ? Color.lerp(accent.previewColor, Colors.white, 0.30)!
      : accent.previewColor;
  final onAccent = dark ? const Color(0xFF082018) : Colors.white;
  final surface = switch ((accent, dark)) {
    (AccentTheme.freshMint, false) => const Color(0xFFF1FAF5),
    (AccentTheme.royalBlue, false) => const Color(0xFFF2F7FF),
    (AccentTheme.sunsetOrange, false) => const Color(0xFFFFF8F1),
    (AccentTheme.lavender, false) => const Color(0xFFF8F5FF),
    (AccentTheme.emerald, false) => const Color(0xFFF0FAF6),
    (AccentTheme.freshMint, true) => const Color(0xFF101D18),
    (AccentTheme.royalBlue, true) => const Color(0xFF101925),
    (AccentTheme.sunsetOrange, true) => const Color(0xFF21180F),
    (AccentTheme.lavender, true) => const Color(0xFF1B1525),
    (AccentTheme.emerald, true) => const Color(0xFF071A25),
  };
  final panel = dark ? Color.lerp(surface, Colors.white, 0.07)! : Colors.white;
  final onSurface = dark ? const Color(0xFFF0F4EF) : const Color(0xFF18231E);
  final muted = dark ? const Color(0xFFB2C0B9) : const Color(0xFF52635A);
  final border = dark ? const Color(0xFF34464A) : const Color(0xFFD8E4DC);
  final negative = dark ? const Color(0xFFFF9B8E) : const Color(0xFFB42318);
  final warning = dark ? const Color(0xFFFFC46B) : const Color(0xFF9A5B00);
  final positive = dark ? const Color(0xFF71E0B8) : const Color(0xFF087F5B);

  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: accentColor,
        brightness: brightness,
        surface: surface,
      ).copyWith(
        primary: accentColor,
        onPrimary: onAccent,
        secondary: warning,
        onSecondary: dark ? const Color(0xFF261800) : Colors.white,
        tertiary: positive,
        onTertiary: dark ? const Color(0xFF07261C) : Colors.white,
        error: negative,
        onError: dark ? const Color(0xFF330B08) : Colors.white,
        surface: surface,
        onSurface: onSurface,
        surfaceContainerLowest: surface,
        surfaceContainerLow: panel,
        surfaceContainer: panel,
        surfaceContainerHigh: Color.lerp(panel, border, 0.25)!,
        onSurfaceVariant: muted,
        outline: border,
        outlineVariant: border,
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: surface,
    dividerColor: border,
    extensions: [
      FinanceColors(
        panel: panel,
        panelBorder: border,
        mutedText: muted,
        subtleText: dark ? const Color(0xFF87968F) : const Color(0xFF66766D),
        positive: positive,
        warning: warning,
        negative: negative,
        navigation: dark ? Color.lerp(surface, Colors.black, 0.2)! : panel,
        selectedNavigation: accentColor.withValues(alpha: dark ? 0.20 : 0.12),
      ),
    ],
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerLow,
      labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colorScheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? Color.lerp(surface, Colors.black, 0.2) : panel,
      indicatorColor: accentColor.withValues(alpha: dark ? 0.20 : 0.12),
      labelTextStyle: WidgetStatePropertyAll(TextStyle(color: muted)),
    ),
  );
}
