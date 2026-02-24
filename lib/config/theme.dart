import 'package:flutter/material.dart';

class AppTheme {
  // Primary brand colors - customize these for your app
  static const Color primaryColor = Color(0xFF6366F1);
  static const Color secondaryColor = Color(0xFF8B5CF6);
  static const Color accentColor = Color(0xFF06B6D4);

  // Pre-computed alpha colors for performance (avoid .withValues() in build methods)
  static const Color white05 = Color(0x0DFFFFFF); // 5% white
  static const Color white08 = Color(0x14FFFFFF); // 8% white
  static const Color white10 = Color(0x1AFFFFFF); // 10% white
  static const Color white15 = Color(0x26FFFFFF); // 15% white
  static const Color white20 = Color(0x33FFFFFF); // 20% white
  static const Color white30 = Color(0x4DFFFFFF); // 30% white
  static const Color white40 = Color(0x66FFFFFF); // 40% white
  static const Color white50 = Color(0x80FFFFFF); // 50% white
  static const Color white60 = Color(0x99FFFFFF); // 60% white
  static const Color white70 = Color(0xB3FFFFFF); // 70% white
  static const Color white80 = Color(0xCCFFFFFF); // 80% white
  static const Color white90 = Color(0xE6FFFFFF); // 90% white

  static const Color black10 = Color(0x1A000000); // 10% black
  static const Color black20 = Color(0x33000000); // 20% black
  static const Color black30 = Color(0x4D000000); // 30% black
  static const Color black40 = Color(0x66000000); // 40% black
  static const Color black50 = Color(0x80000000); // 50% black
  static const Color black60 = Color(0x99000000); // 60% black

  // Common gradients as static constants
  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [white08, Color(0x05FFFFFF)],
  );

  // Light Theme
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );

  // Dark Theme
  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.dark,
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF1A1A1A),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF00D46A), width: 1),
      ),
    ),
  );
}
