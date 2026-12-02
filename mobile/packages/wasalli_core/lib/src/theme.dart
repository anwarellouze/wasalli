import 'package:flutter/material.dart';

/// Palette inspirée du modèle Figma Food Delivery, unifiée pour les deux applications Wasalli.
class Brand {
  Brand._();
  static const primary = Color(0xFFFF7622);
  static const primaryDark = Color(0xFFE05D10);
  static const primarySoft = Color(0xFFFFF1E6);
  static const darkHeader = Color(0xFF121223);
  static const darkSurface = Color(0xFF1E1E2E);
  static const ink = Color(0xFF181C2E);
  static const inkSecondary = Color(0xFF32343E);
  static const muted = Color(0xFF646982);
  static const hint = Color(0xFFA0A5BA);
  static const background = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF6F8FA);
  static const inputFill = Color(0xFFF0F5FA);
  static const circleButton = Color(0xFFECF0F4);
  static const outline = Color(0xFFE9EDF2);
  static const success = Color(0xFF059C6A);
  static const warning = Color(0xFFFB6D3A);
  static const warningText = Color(0xFF9A6208);
  static const danger = Color(0xFFE04444);
  static const star = Color(0xFFFF7622);
}

ThemeData buildWasalliTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Brand.primary, brightness: Brightness.light).copyWith(
    primary: Brand.primary,
    onPrimary: Colors.white,
    primaryContainer: Brand.primarySoft,
    onPrimaryContainer: Brand.primaryDark,
    secondary: Brand.ink,
    tertiary: Brand.success,
    error: Brand.danger,
    surface: Colors.white,
    onSurface: Brand.ink,
    surfaceContainerHighest: Brand.surfaceVariant,
    onSurfaceVariant: Brand.muted,
    outline: Brand.outline,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Brand.ink, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Brand.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Brand.inputFill,
      hintStyle: const TextStyle(color: Brand.hint, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Brand.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: 0.4),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        side: const BorderSide(color: Brand.outline, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Brand.primarySoft,
      elevation: 4,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? Brand.primary : Brand.muted,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      side: const BorderSide(color: Brand.outline),
    ),
    dividerTheme: const DividerThemeData(color: Brand.outline, space: 1),
  );
}
