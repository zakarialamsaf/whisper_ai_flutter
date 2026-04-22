import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const bgBase = Color(0xFF0A0D13);
  static const bgPrimary = Color(0xFF0D1117);
  static const bgSecondary = Color(0xFF161B22);
  static const bgTertiary = Color(0xFF1C2129);
  static const borderPrimary = Color(0xFF21262D);
  static const borderSecondary = Color(0xFF30363D);
  static const textMuted = Color(0xFF484F58);
  static const textSecondary = Color(0xFF6E7681);
  static const textTertiary = Color(0xFF8B949E);
  static const textBody = Color(0xFFE6EDF3);
  static const textPrimary = Color(0xFFF0F6FC);
  static const accentBlue = Color(0xFF58A6FF);
  static const buttonBlue = Color(0xFF1F6FEB);
  static const borderBlueActive = Color(0xFF388BFD);
  static const bgAccentBlue = Color(0xFF1F3D5C);
  static const success = Color(0xFF3FB950);
  static const bgSuccess = Color(0xFF1A3A2A);
  static const error = Color(0xFFF85149);
  static const bgError = Color(0xFF2D1418);
  static const orange = Color(0xFFF59E0B);
  static const bgOrange = Color(0xFF2A2118);
  static const bgResultHeader = Color(0xFF1A2332);
  static const bgConfidence = Color(0xFF1A2E1A);
}

class AppGradients {
  static const bg = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.bgBase, AppColors.bgPrimary],
  );

  static const surface = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.bgSecondary, AppColors.bgTertiary],
  );

  static const accent = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.accentBlue, AppColors.borderBlueActive],
  );

  static const record = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF85149), Color(0xFFDA3633)],
  );
}

class AppShadows {
  static List<BoxShadow> glow(Color color) => [
        BoxShadow(color: color.withOpacity(0.35), blurRadius: 24),
      ];

  static const card = [
    BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 4)),
  ];
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.accentBlue,
    brightness: Brightness.dark,
  ).copyWith(
    surface: AppColors.bgPrimary,
    primary: AppColors.accentBlue,
    secondary: AppColors.bgSecondary,
    error: AppColors.error,
    onSurface: AppColors.textBody,
    outline: AppColors.borderPrimary,
  );

  final textTheme = GoogleFonts.interTextTheme().apply(
    bodyColor: AppColors.textBody,
    displayColor: AppColors.textPrimary,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.bgPrimary,
    textTheme: textTheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.bgSecondary,
      indicatorColor: AppColors.bgAccentBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.accentBlue
                : AppColors.textTertiary,
            size: 22,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
            color: states.contains(WidgetState.selected)
                ? AppColors.accentBlue
                : AppColors.textTertiary,
          )),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.bgSecondary,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: AppColors.borderPrimary),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accentBlue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.accentBlue,
      foregroundColor: Colors.white,
      elevation: 8,
    ),
    bottomAppBarTheme: const BottomAppBarThemeData(
      color: AppColors.bgSecondary,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSecondary),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSecondary),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accentBlue, width: 1.5),
      ),
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.bgSecondary,
      contentTextStyle: const TextStyle(color: AppColors.textBody, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
