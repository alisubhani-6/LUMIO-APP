import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Core Palette
  static const Color lavender = Color(0xFFCFA8F0);
  static const Color lavenderLight = Color(0xFFEBD9FA);
  static const Color lavenderDark = Color(0xFF9E6CC9);

  static const Color orange = Color(0xFFEE5A20);
  static const Color orangeLight = Color(0xFFFDE5DC);

  static const Color mintGreen = Color(0xFF6EC6A8);
  static const Color mintLight = Color(0xFFDDF4EC);

  // Neutrals (Light Mode)
  static const Color white = Color(0xFFFFFFFF);
  static const Color charcoal = Color(0xFF18181B);
  static const Color charcoalMuted = Color(0xFF52525B);
  static const Color lightGrey = Color(0xFFF4F4F6);
  static const Color borderLight = Color(0xFFE4E4E7);

  // Neutrals (Dark Mode)
  static const Color darkBackground = Color(0xFF111114);
  static const Color darkSurface = Color(0xFF1C1C22);
  static const Color darkSurfaceElevated = Color(0xFF26262E);
  static const Color darkTextPrimary = Color(0xFFF4F4F6);
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
  static const Color borderDark = Color(0xFF2E2E38);

  // Semantic Status Colors
  static const Color success = mintGreen;
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);
}