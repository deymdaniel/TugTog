import 'package:flutter/material.dart';

class AppColors {
  // Light Theme Colors
  static const Color primary = Color(0xFFE11D48); // Rose 600
  static const Color onPrimary = Colors.white;
  static const Color secondary = Color(0xFFFB7185); // Rose 400
  static const Color accent = Color(0xFF2563EB); // Blue 600
  static const Color onAccent = Colors.white;
  static const Color background = Color(0xFFFFF1F2); // Rose 50
  static const Color surface = Colors.white;
  static const Color foreground = Color(0xFF881337); // Rose 900 (deep wine text)
  static const Color textSecondary = Color(0xFF9F1239); // Rose 800
  static const Color border = Color(0xFF881337); // Bold dark burgundy borders
  static const Color muted = Color(0xFFFDA4AF); // Rose 300
  static const Color error = Color(0xFFDC2626); // Red 600

  // Dark Theme Colors
  static const Color darkPrimary = Color(0xFFF43F5E); // Rose 500
  static const Color darkOnPrimary = Colors.white;
  static const Color darkSecondary = Color(0xFFFDA4AF);
  static const Color darkAccent = Color(0xFF3B82F6); // Blue 500
  static const Color darkBackground = Color(0xFF0F0B0C); // Deep black-wine
  static const Color darkSurface = Color(0xFF1C1315); // Deep charcoal-wine card
  static const Color darkForeground = Color(0xFFFFE4E6); // Rose 100 text
  static const Color darkTextSecondary = Color(0xFFFB7185);
  static const Color darkBorder = Color(0xFFFB7185); // Light rose borders in dark mode
}

class AppTheme {
  static const double borderWidth = 2.0;
  static const double borderRadius = 12.0;

  static OutlineInputBorder _buildInputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      borderSide: BorderSide(color: color, width: borderWidth),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        secondary: AppColors.secondary,
        tertiary: AppColors.accent,
        onTertiary: AppColors.onAccent,
        surface: AppColors.surface,
        onSurface: AppColors.foreground,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: const BorderSide(color: AppColors.border, width: borderWidth),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.foreground,
        elevation: 0,
        centerTitle: true,
        shape: Border(
          bottom: BorderSide(color: AppColors.border, width: borderWidth),
        ),
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: AppColors.accent,
        textTheme: ButtonTextTheme.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          elevation: 4,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: const BorderSide(color: AppColors.border, width: borderWidth),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.foreground,
          side: const BorderSide(color: AppColors.border, width: borderWidth),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        labelStyle: const TextStyle(color: AppColors.foreground, fontWeight: FontWeight.bold),
        hintStyle: TextStyle(color: AppColors.foreground.withValues(alpha: 0.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: _buildInputBorder(AppColors.border),
        enabledBorder: _buildInputBorder(AppColors.border),
        focusedBorder: _buildInputBorder(AppColors.primary),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w900, fontSize: 32),
        headlineMedium: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w800, fontSize: 24),
        titleLarge: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.bold, fontSize: 20),
        bodyLarge: TextStyle(color: AppColors.foreground, fontSize: 16, height: 1.4),
        bodyMedium: TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.4),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: AppColors.darkPrimary,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkPrimary,
        onPrimary: AppColors.darkOnPrimary,
        secondary: AppColors.darkSecondary,
        tertiary: AppColors.darkAccent,
        onTertiary: Colors.white,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkForeground,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: const BorderSide(color: AppColors.darkBorder, width: borderWidth),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkForeground,
        elevation: 0,
        centerTitle: true,
        shape: Border(
          bottom: BorderSide(color: AppColors.darkBorder, width: borderWidth),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkAccent,
          foregroundColor: Colors.white,
          elevation: 4,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: const BorderSide(color: AppColors.darkBorder, width: borderWidth),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkForeground,
          side: const BorderSide(color: AppColors.darkBorder, width: borderWidth),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        labelStyle: const TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.bold),
        hintStyle: TextStyle(color: AppColors.darkForeground.withValues(alpha: 0.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: _buildInputBorder(AppColors.darkBorder),
        enabledBorder: _buildInputBorder(AppColors.darkBorder),
        focusedBorder: _buildInputBorder(AppColors.darkPrimary),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w900, fontSize: 32),
        headlineMedium: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w800, fontSize: 24),
        titleLarge: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.bold, fontSize: 20),
        bodyLarge: TextStyle(color: AppColors.darkForeground, fontSize: 16, height: 1.4),
        bodyMedium: TextStyle(color: AppColors.darkTextSecondary, fontSize: 14, height: 1.4),
      ),
    );
  }
}
