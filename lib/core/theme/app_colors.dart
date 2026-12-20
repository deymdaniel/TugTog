// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Shared color tokens for TugTog's light and dark themes.
class AppColors {
  AppColors._();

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
  static const Color darkBorder = Colors.transparent;
}
