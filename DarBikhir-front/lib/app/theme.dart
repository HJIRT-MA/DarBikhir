import 'package:flutter/material.dart';

class DarBikhirColors {
  DarBikhirColors._();

  static const Color primaryGreen = Color(0xFF16665D);
  static const Color darkGreen = Color(0xFF17343A);
  static const Color lightGreen = Color(0xFFEAF3F0);
  static const Color goldAccent = Color(0xFFB78639);
  static const Color background = Color(0xFFF8FAF9);
  static const Color surface = Colors.white;
}

class DarBikhirTheme {
  DarBikhirTheme._();

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: DarBikhirColors.primaryGreen,
      brightness: Brightness.light,
    );

    final colorScheme = baseScheme.copyWith(
      primary: DarBikhirColors.primaryGreen,
      onPrimary: Colors.white,
      primaryContainer: DarBikhirColors.lightGreen,
      onPrimaryContainer: DarBikhirColors.darkGreen,
      secondary: DarBikhirColors.goldAccent,
      onSecondary: Colors.white,
      surface: DarBikhirColors.surface,
      onSurface: DarBikhirColors.darkGreen,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: DarBikhirColors.background,
      // Above the navigation bar.
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      appBarTheme: const AppBarTheme(
        backgroundColor: DarBikhirColors.surface,
        foregroundColor: DarBikhirColors.darkGreen,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: DarBikhirColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: DarBikhirColors.primaryGreen.withValues(alpha: 0.12),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: DarBikhirColors.primaryGreen,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: DarBikhirColors.primaryGreen,
          side:
              const BorderSide(color: DarBikhirColors.primaryGreen, width: 1.4),
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
