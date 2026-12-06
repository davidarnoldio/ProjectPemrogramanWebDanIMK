import 'package:flutter/material.dart';

/// UG Attendance — Swiss Minimalist / Editorial Design System
class SwissColors {
  static const Color primaryPurple = Color(0xFF542080);
  static const Color secondaryPurple = Color(0xFF7135A0);
  static const Color purpleTint = Color(0xFFF5EFFA);
  static const Color purpleBorder = Color(0xFFE3D3F2);

  static const Color background = Color(0xFFF7F7F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primaryText = Color(0xFF171717);
  static const Color secondaryText = Color(0xFF777780);
  static const Color border = Color(0xFFE7E7EB);

  static const Color success = Color(0xFF168653);
  static const Color successBg = Color(0xFFE8F5EE);
  static const Color successBorder = Color(0xFFC2E5D3);

  static const Color warning = Color(0xFFD98A24);
  static const Color warningBg = Color(0xFFFEF4E6);
  static const Color warningBorder = Color(0xFFF8DDA8);

  static const Color danger = Color(0xFFD43B3B);
  static const Color dangerBg = Color(0xFFFDECEC);
  static const Color dangerBorder = Color(0xFFF5C2C2);
}

class SwissTheme {
  static const String fontFamily = 'Plus Jakarta Sans';

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: const ColorScheme.light(
        primary: SwissColors.primaryPurple,
        secondary: SwissColors.secondaryPurple,
        surface: SwissColors.surface,
        error: SwissColors.danger,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: SwissColors.primaryText,
        onError: Colors.white,
      ),
      scaffoldBackgroundColor: SwissColors.background,
      dividerColor: SwissColors.border,
      appBarTheme: const AppBarTheme(
        backgroundColor: SwissColors.surface,
        foregroundColor: SwissColors.primaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: SwissColors.primaryText,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: SwissColors.primaryText),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SwissColors.primaryPurple,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SwissColors.surface,
        hintStyle: const TextStyle(
          color: SwissColors.secondaryText,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SwissColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SwissColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SwissColors.primaryPurple, width: 1.5),
        ),
      ),
    );
  }
}
