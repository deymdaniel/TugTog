import 'package:flutter/material.dart';

class AppColors {
  // Light Theme Colors
  static const Color primary = Color(0xFF8B5CF6); // Purple
  static const Color onPrimary = Colors.white;
  static const Color secondary = Color(0xFFA78BFA);
  static const Color accent = Color(0xFF6D28D9);
  static const Color onAccent = Colors.white;
  static const Color background = Color(0xFFFAFAFA); // Off white
  static const Color surface = Colors.white;
  static const Color foreground = Color(0xFF18181B); // Dark grey text
  static const Color textSecondary = Color(0xFF52525B);
  static const Color border = Colors.transparent; 
  static const Color muted = Color(0xFFE4E4E7);
  static const Color error = Color(0xFFEF4444);

  // Dark Theme Colors
  static const Color darkPrimary = Color(0xFF8B5CF6); 
  static const Color darkOnPrimary = Colors.white;
  static const Color darkSecondary = Color(0xFFA78BFA);
  static const Color darkAccent = Color(0xFFC4B5FD);
  static const Color darkBackground = Color(0xFF18181B); // Dark grey
  static const Color darkSurface = Color(0xFF27272A); 
  static const Color darkForeground = Color(0xFFFAFAFA); 
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
  static const Color darkMuted = Color(0xFF3F3F46);
  static const Color darkBorder = Colors.transparent;

  /// Returns an adaptive Liquid Glass fill color that falls back to an opaque
  /// surface when Increase Contrast (`highContrast`) is enabled.
  static Color glassFill(BuildContext context, {double alpha = 0.78}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (MediaQuery.highContrastOf(context)) {
      return isDark ? darkSurface : Colors.white;
    }
    return isDark
        ? darkSurface.withValues(alpha: alpha)
        : Colors.white.withValues(alpha: alpha);
  }

  /// Returns a crisp hairline border for Liquid Glass surfaces, strengthening
  /// contrast when Increase Contrast (`highContrast`) is enabled.
  static Color glassBorder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (MediaQuery.highContrastOf(context)) {
      return isDark ? Colors.white38 : Colors.black26;
    }
    return isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
  }
}

class AppTheme {
  static const double borderWidth = 0.0;
  static const double borderRadius = 20.0;

  /// Minimum Apple HIG typography legibility floor (Caption 2 = 11pt).
  static const double minLegibleFontSize = 11.0;

  /// Apple HIG Caption 2 text style (11pt minimum legibility floor).
  static TextStyle caption2(
    BuildContext context, {
    Color? color,
    FontWeight fontWeight = FontWeight.w600,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(
      fontSize: minLegibleFontSize,
      fontWeight: fontWeight,
      height: 1.2,
      color: color ?? (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
    );
  }

  static const PageTransitionsTheme _pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    },
  );

  static OutlineInputBorder _buildInputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      borderSide: BorderSide.none,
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
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: AppColors.primary,
        textTheme: ButtonTextTheme.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.foreground,
          side: const BorderSide(color: AppColors.muted, width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        labelStyle: const TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: AppColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: _buildInputBorder(AppColors.border),
        enabledBorder: _buildInputBorder(AppColors.border),
        focusedBorder: _buildInputBorder(AppColors.border),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w800, fontSize: 32),
        headlineMedium: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w700, fontSize: 24),
        titleLarge: TextStyle(color: AppColors.foreground, fontWeight: FontWeight.w700, fontSize: 20),
        bodyLarge: TextStyle(color: AppColors.foreground, fontSize: 16, height: 1.4),
        bodyMedium: TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.4),
        bodySmall: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.35),
        labelSmall: TextStyle(
          color: AppColors.textSecondary,
          fontSize: minLegibleFontSize,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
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
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.darkForeground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkForeground,
          side: const BorderSide(color: AppColors.darkTextSecondary, width: 1.0),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        labelStyle: const TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: AppColors.darkTextSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        border: _buildInputBorder(AppColors.darkBorder),
        enabledBorder: _buildInputBorder(AppColors.darkBorder),
        focusedBorder: _buildInputBorder(AppColors.darkBorder),
        errorBorder: _buildInputBorder(AppColors.error),
        focusedErrorBorder: _buildInputBorder(AppColors.error),
      ),
      pageTransitionsTheme: _pageTransitionsTheme,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w800, fontSize: 32),
        headlineMedium: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w700, fontSize: 24),
        titleLarge: TextStyle(color: AppColors.darkForeground, fontWeight: FontWeight.w700, fontSize: 20),
        bodyLarge: TextStyle(color: AppColors.darkForeground, fontSize: 16, height: 1.4),
        bodyMedium: TextStyle(color: AppColors.darkTextSecondary, fontSize: 14, height: 1.4),
        bodySmall: TextStyle(color: AppColors.darkTextSecondary, fontSize: 12, height: 1.35),
        labelSmall: TextStyle(
          color: AppColors.darkTextSecondary,
          fontSize: minLegibleFontSize,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );
  }
}
