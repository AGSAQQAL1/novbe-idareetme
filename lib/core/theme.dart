import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand palette extracted directly from the provided UI mockups
  static const Color navy = Color(0xFF1E3A70);
  static const Color navyDark = Color(0xFF102247);
  static const Color primaryBlue = Color(0xFF2F80ED);
  static const Color buttonBlue = Color(0xFF2F6DB5);
  static const Color teal = Color(0xFF3F97A2);
  static const Color tealBright = Color(0xFF3CA3BA);
  static const Color tealSurface = Color(0xFFE7F2F3);
  static const Color tealChip = Color(0xFFCDE3E6);

  // Neutral Light
  static const Color bgLight = Color(0xFFF3F5FA);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color surfaceTintLight = Color(0xFFE4ECF9);
  static const Color borderLight = Color(0xFFDCE2EE);
  static const Color textDark = Color(0xFF141D35);
  static const Color textMuted = Color(0xFF637085);

  // Neutral Dark
  static const Color bgDark = Color(0xFF0E1420);
  static const Color cardDark = Color(0xFF182235);
  static const Color surfaceTintDark = Color(0xFF1E2D48);
  static const Color borderDark = Color(0xFF2B3A57);
  static const Color textLight = Color(0xFFF1F5FB);
  static const Color textMutedDark = Color(0xFF9AA9C2);

  // Semantic accents from mockups
  static const Color green = Color(0xFF26A96C);
  static const Color greenSoft = Color(0xFFDFF5EA);
  static const Color amberCard = Color(0xFF8C6B0F);
  static const Color amberSoft = Color(0xFFFFF4D6);
  static const Color amber = Color(0xFFC48A18);
  static const Color purple = Color(0xFF6C3E9B);
  static const Color purpleSoft = Color(0xFFEEE6F7);
  static const Color red = Color(0xFFE0484D);
  static const Color redSoft = Color(0xFFFCE3E4);
  static const Color blueCard = Color(0xFF3B73B9);
  static const Color greyLock = Color(0xFF8E99AB);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryBlue,
      brightness: Brightness.light,
      primary: AppColors.primaryBlue,
      secondary: AppColors.teal,
      surface: AppColors.cardLight,
      error: AppColors.red,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bgLight,
      cardTheme: CardThemeData(
        color: AppColors.cardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE8ECF4)),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgLight,
        foregroundColor: AppColors.textDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.textDark,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.teal, width: 1.5),
        ),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.navy,
        unselectedItemColor: Color(0xFF7B879B),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFFE6EBF3), thickness: 1),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryBlue,
      brightness: Brightness.dark,
      primary: const Color(0xFF5A9CFF),
      secondary: const Color(0xFF52B8C4),
      surface: AppColors.cardDark,
      error: const Color(0xFFFF6B6F),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bgDark,
      cardTheme: CardThemeData(
        color: AppColors.cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderDark),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgDark,
        foregroundColor: AppColors.textLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.textLight,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF151E2E),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF52B8C4), width: 1.5),
        ),
        hintStyle: const TextStyle(color: AppColors.textMutedDark, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF3E89F5),
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF131B2B),
        selectedItemColor: Color(0xFF7CB4FF),
        unselectedItemColor: Color(0xFF8393AD),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.borderDark, thickness: 1),
    );
  }
}

extension ThemeContextX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardBg => isDark ? AppColors.cardDark : AppColors.cardLight;
  Color get pageBg => isDark ? AppColors.bgDark : AppColors.bgLight;
  Color get primaryText => isDark ? AppColors.textLight : AppColors.textDark;
  Color get mutedText => isDark ? AppColors.textMutedDark : AppColors.textMuted;
  Color get softBorder => isDark ? AppColors.borderDark : const Color(0xFFE5EAF2);
  Color get tintBlueBg => isDark ? AppColors.surfaceTintDark : const Color(0xFFD5E1F6);
}
