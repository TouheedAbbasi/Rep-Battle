import 'package:flutter/material.dart';

import 'constants.dart';

const String _display = 'BarlowCondensed';

/// Fight-poster look: flat colors, cut corners, condensed headlines.
ThemeData buildRepClubTheme() {
  const BeveledRectangleBorder cut = BeveledRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
  );
  const TextStyle head = TextStyle(
    fontFamily: _display,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    letterSpacing: 0.8,
  );
  final TextTheme base = ThemeData(brightness: Brightness.dark, fontFamily: 'Barlow').textTheme;

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: AppColors.obsidian,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      },
    ),
    colorScheme: const ColorScheme.dark(
      primary: AppColors.lime,
      onPrimary: AppColors.obsidian,
      secondary: AppColors.cyan,
      onSecondary: AppColors.obsidian,
      error: AppColors.magenta,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
    ),
    textTheme: base.copyWith(
      displayLarge: head.copyWith(fontSize: 46),
      displayMedium: head.copyWith(fontSize: 34),
      headlineLarge: head.copyWith(fontSize: 40),
      titleLarge: head.copyWith(fontSize: 24),
    ),
    cardTheme: const CardThemeData(color: AppColors.surface, elevation: 0, shape: cut),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surfaceElevated, shape: cut),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: cut, minimumSize: const Size(48, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: cut, minimumSize: const Size(48, 48)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.obsidian,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: AppColors.textPrimary,
      titleTextStyle: head.copyWith(fontSize: 26),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.lime,
      unselectedItemColor: AppColors.textMuted,
      type: BottomNavigationBarType.fixed,
    ),
  );
}
