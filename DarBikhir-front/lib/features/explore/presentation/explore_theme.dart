import 'package:flutter/material.dart';

/// Colors of the map screen. Every text pair used on them has a contrast of at least 4.5.
class ExploreColors {
  ExploreColors._();

  /// Text on the bright teal.
  static const ink = Color(0xFF0D1B1A);
  static const background = Color(0xFF121716);
  static const surface = Color(0xFF1B2221);
  static const surfaceHigh = Color(0xFF28312F);
  static const outline = Color(0xFF3D4947);
  static const text = Color(0xFFF2F6F5);
  static const mutedText = Color(0xFFA9B7B4);

  /// `Colors.teal.shade200`: banner, selected pin, links.
  static const accent = Color(0xFF80CBC4);

  /// `Colors.teal.shade800`: pins of the zone, under white text.
  static const accentStrong = Color(0xFF00695C);
  /// Pin of a place found by the search, different from the prices and from the zone.
  static const place = Color(0xFFC2410C);
  static const alert = Color(0xFFFF7A6B);
}

ThemeData exploreTheme() {
  const scheme = ColorScheme.dark(
    primary: ExploreColors.accent,
    onPrimary: ExploreColors.ink,
    primaryContainer: ExploreColors.accentStrong,
    onPrimaryContainer: Colors.white,
    secondary: ExploreColors.accent,
    onSecondary: ExploreColors.ink,
    secondaryContainer: ExploreColors.surfaceHigh,
    onSecondaryContainer: ExploreColors.text,
    surface: ExploreColors.surface,
    onSurface: ExploreColors.text,
    onSurfaceVariant: ExploreColors.mutedText,
    outline: ExploreColors.outline,
    outlineVariant: ExploreColors.outline,
    error: ExploreColors.alert,
    onError: ExploreColors.ink,
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ExploreColors.background,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: rounded,
        minimumSize: const Size(48, 48),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ExploreColors.text,
        side: const BorderSide(color: ExploreColors.outline),
        shape: rounded,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ExploreColors.surfaceHigh,
      hintStyle: const TextStyle(color: ExploreColors.mutedText),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ExploreColors.accent, width: 1.5),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: ExploreColors.surfaceHigh,
      side: BorderSide(color: ExploreColors.outline),
      labelStyle: TextStyle(color: ExploreColors.text),
      deleteIconColor: ExploreColors.mutedText,
    ),
  );
}
