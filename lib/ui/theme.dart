import 'package:material_ui/material_ui.dart';

/// Deep ocean sonar & steel naval tabletop theme for Battleship.
class BattleshipTheme {
  BattleshipTheme._();

  static const Color abyss = Color(0xFF06131F);
  static const Color oceanDark = Color(0xFF0A1F33);
  static const Color ocean = Color(0xFF0E2B44);
  static const Color oceanSurface = Color(0xFF143654);
  static const Color gridBorder = Color(0xFF23537A);

  static const Color foam = Color(0xFFF1F5F9);
  static const Color mist = Color(0xFF9FB4C9);

  static const Color sonar = Color(0xFF22D3EE);
  static const Color sonarLight = Color(0xFF67E8F9);
  static const Color brass = Color(0xFFF59E0B);
  static const Color brassLight = Color(0xFFFDE68A);

  static const Color steel = Color(0xFF64748B);
  static const Color steelLight = Color(0xFF94A3B8);
  static const Color steelDark = Color(0xFF334155);

  static const Color hitRed = Color(0xFFEF4444);
  static const Color hitRedDark = Color(0xFF991B1B);
  static const Color sunkCrimson = Color(0xFFDC2626);
  static const Color missSplash = Color(0xFFCBD5E1);
  static const Color readyGreen = Color(0xFF10B981);

  static ThemeData buildTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: sonar,
      brightness: Brightness.dark,
      surface: ocean,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: scheme,
      scaffoldBackgroundColor: abyss,
      appBarTheme: const AppBarTheme(
        backgroundColor: abyss,
        foregroundColor: foam,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: oceanSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: gridBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foam,
          side: const BorderSide(color: gridBorder, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: oceanSurface,
        contentTextStyle: const TextStyle(color: foam),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: gridBorder),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
