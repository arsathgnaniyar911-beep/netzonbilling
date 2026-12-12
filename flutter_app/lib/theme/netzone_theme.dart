import 'package:flutter/material.dart';

class NetzoneColors {
  static const Color navyPrimary = Color(0xFF0B1F3A);
  static const Color navyDeep = Color(0xFF071629);
  static const Color navySecondary = Color(0xFF163A63);
  static const Color navyAccent = Color(0xFF164B85);
  static const Color chartBlue = Color(0xFF4E7FB8);
  static const Color bgLight = Color(0xFFF4F7FB);
  static const Color blueLight = Color(0xFFE8EFF8);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textMain = Color(0xFF172338);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMutedDark = Color(0xFF9FB4CE);
  static const Color textSoftLight = Color(0xFFCBD8E8);
  static const Color borderSubtle = Color(0xFFDCE4EF);
  static const Color statusSuccess = Color(0xFF16805D);
  static const Color statusWarning = Color(0xFFD99722);
  static const Color statusError = Color(0xFFD64545);
}

class NetzoneTheme {
  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Poppins',
      colorScheme: ColorScheme.fromSeed(
        seedColor: NetzoneColors.navyPrimary,
        primary: NetzoneColors.navyPrimary,
        secondary: NetzoneColors.navySecondary,
        surface: NetzoneColors.cardWhite,
        error: NetzoneColors.statusError,
      ),
      scaffoldBackgroundColor: NetzoneColors.bgLight,
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: NetzoneColors.cardWhite,
        foregroundColor: NetzoneColors.navyPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: NetzoneColors.cardWhite,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: NetzoneColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NetzoneColors.cardWhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: NetzoneColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: NetzoneColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: NetzoneColors.navySecondary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: NetzoneColors.statusError),
        ),
        hintStyle: const TextStyle(
          color: NetzoneColors.textSecondary,
          fontSize: 13,
        ),
        labelStyle: const TextStyle(
          color: NetzoneColors.textMain,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: NetzoneColors.navyPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NetzoneColors.navyPrimary,
          backgroundColor: NetzoneColors.cardWhite,
          side: const BorderSide(color: NetzoneColors.borderSubtle),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      dividerColor: NetzoneColors.borderSubtle,
    );
  }

  static const TextStyle monoNum = TextStyle(
    fontFamily: 'Poppins',
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
