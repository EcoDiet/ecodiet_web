import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/app_colors.dart';

/// Thème de l'app : textes, couleurs, barres de titre et champs de saisie.
ThemeData buildAppTheme() {
  final baseTextTheme = GoogleFonts.interTextTheme();
  final titleTextTheme = GoogleFonts.montserratTextTheme();

  final mainTextTheme = baseTextTheme.copyWith(
    displayLarge: titleTextTheme.displayLarge,
    displayMedium: titleTextTheme.displayMedium,
    displaySmall: titleTextTheme.displaySmall,
    headlineLarge: titleTextTheme.headlineLarge,
    headlineMedium: titleTextTheme.headlineMedium,
    headlineSmall: titleTextTheme.headlineSmall,
    titleLarge: titleTextTheme.titleLarge,
    titleMedium: titleTextTheme.titleMedium,
    titleSmall: titleTextTheme.titleSmall,
  );

  return ThemeData(
    textTheme: mainTextTheme,
    scaffoldBackgroundColor: AppColors.beige,
    colorScheme: const ColorScheme.light(
      primary: AppColors.green,
      secondary: AppColors.orange,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.beige,
      iconTheme: const IconThemeData(color: AppColors.orange),
      titleTextStyle: GoogleFonts.montserrat(
        color: AppColors.text,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.lightGreen),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.lightGreen, width: 2),
      ),
      prefixIconColor: AppColors.orange,
    ),
  );
}
