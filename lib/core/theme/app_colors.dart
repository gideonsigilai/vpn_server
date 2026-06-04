import 'package:flutter/material.dart';

class AppColors {
  // Theme agnostic accent colors
  static const Color primary = Color(0xFF3080C0);
  static const Color accent = Color(0xFF80E0F0);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3080C0);

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF0B0B18);
  static const Color darkSurface = Color(0xFF13132B);
  static const Color darkBorder = Color(0x12FFFFFF);
  static const Color darkTextPrimary = Color(0xE6FFFFFF);
  static const Color darkTextSecondary = Color(0x59FFFFFF);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF0F2F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0x12000000);
  static const Color lightTextPrimary = Color(0xDA000000);
  static const Color lightTextSecondary = Color(0x61000000);

  // Legacy / Backward Compatibility colors
  static const Color textPrimary = darkTextPrimary;
  static const Color textSecondary = darkTextSecondary;
  static const Color background = darkBackground;
}

