import 'package:flutter/material.dart';

/// Palette de marque Wasalli (identique aux tableaux de bord web).
class Brand {
  Brand._();
  static const blue = Color(0xFF2A55D4);
  static const blueDark = Color(0xFF1B45B8);
  static const navy = Color(0xFF0E2766);
  static const ink = Color(0xFF0B1A3D);
  static const chaux = Color(0xFFF2F5F9);
  static const success = Color(0xFF11795A);
  static const warning = Color(0xFFD99A1E);
  static const warningText = Color(0xFF9A6208);
  static const danger = Color(0xFFC4321C);
  static const star = Color(0xFFF59E0B);
}

ThemeData buildWasalliTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Brand.blue, brightness: Brightness.light).copyWith(
    primary: Brand.blue,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFDCE5FB),
    onPrimaryContainer: Brand.navy,
    secondary: Brand.navy,
    tertiary: Brand.success,
    error: Brand.danger,
    surface: Colors.white,
    onSurface: Brand.ink,
    surfaceContainerHighest: const Color(0xFFE6ECF5),
    onSurfaceVariant: const Color(0xFF52607D),
    outline: const Color(0xFFC3CDDD),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.chaux,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Brand.ink, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE1E7F1)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFC3CDDD))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Brand.blue, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFDCE5FB),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: const BorderSide(color: Color(0xFFC3CDDD)),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFE1E7F1), space: 1),
  );
}
