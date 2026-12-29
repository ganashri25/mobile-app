import 'package:flutter/material.dart';

abstract final class FamilygridColors {
  static const deepNavy = Color(0xFF16213E);
  static const teal = Color(0xFF0F766E);
  static const mint = Color(0xFF5EEAD4);
  static const cream = Color(0xFFFFF8ED);
  static const coral = Color(0xFFF97360);
}

abstract final class FamilygridTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: FamilygridColors.teal,
      brightness: Brightness.light,
    ).copyWith(
      primary: FamilygridColors.teal,
      onPrimary: FamilygridColors.cream,
      secondary: FamilygridColors.mint,
      onSecondary: FamilygridColors.deepNavy,
      tertiary: FamilygridColors.coral,
      onTertiary: FamilygridColors.deepNavy,
      surface: FamilygridColors.cream,
      onSurface: FamilygridColors.deepNavy,
      error: FamilygridColors.coral,
      onError: FamilygridColors.deepNavy,
      outline: FamilygridColors.teal,
    );

    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: FamilygridColors.cream,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: FamilygridColors.cream,
        foregroundColor: FamilygridColors.deepNavy,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        iconTheme: IconThemeData(color: FamilygridColors.teal),
        titleTextStyle: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      iconTheme: const IconThemeData(color: FamilygridColors.teal),
      cardTheme: CardThemeData(
        color: FamilygridColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: FamilygridColors.teal.withValues(alpha: 0.2)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FamilygridColors.teal,
          foregroundColor: FamilygridColors.cream,
          disabledBackgroundColor:
              FamilygridColors.teal.withValues(alpha: 0.35),
          disabledForegroundColor: FamilygridColors.deepNavy,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FamilygridColors.cream,
        labelStyle: const TextStyle(
          color: FamilygridColors.deepNavy,
          fontWeight: FontWeight.w500,
        ),
        helperStyle: const TextStyle(
          color: FamilygridColors.deepNavy,
          fontWeight: FontWeight.w500,
        ),
        errorStyle: const TextStyle(
          color: FamilygridColors.deepNavy,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: FamilygridColors.teal,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: FamilygridColors.teal,
        suffixIconColor: FamilygridColors.teal,
        hintStyle: TextStyle(
          color: FamilygridColors.deepNavy.withValues(alpha: 0.72),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FamilygridColors.teal),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: FamilygridColors.deepNavy,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FamilygridColors.coral),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FamilygridColors.teal,
        linearTrackColor: FamilygridColors.mint,
      ),
      dividerTheme: DividerThemeData(
        color: FamilygridColors.teal.withValues(alpha: 0.22),
        thickness: 1,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: FamilygridColors.teal,
        selectionColor: FamilygridColors.mint,
        selectionHandleColor: FamilygridColors.teal,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 30,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.8,
        ),
        headlineSmall: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        labelLarge: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 16,
          height: 1.55,
        ),
        bodyMedium: TextStyle(
          color: FamilygridColors.deepNavy,
          fontSize: 14,
          height: 1.5,
        ),
      ),
    );
  }

  static ThemeData get dark {
    const surface = Color(0xFF1D2A4A);
    final scheme = ColorScheme.fromSeed(
      seedColor: FamilygridColors.mint,
      brightness: Brightness.dark,
    ).copyWith(
      primary: FamilygridColors.mint,
      onPrimary: FamilygridColors.deepNavy,
      secondary: FamilygridColors.teal,
      onSecondary: FamilygridColors.cream,
      tertiary: FamilygridColors.coral,
      onTertiary: FamilygridColors.deepNavy,
      surface: surface,
      onSurface: FamilygridColors.cream,
      error: FamilygridColors.coral,
      onError: FamilygridColors.deepNavy,
      outline: FamilygridColors.mint,
    );

    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: FamilygridColors.deepNavy,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: FamilygridColors.deepNavy,
        foregroundColor: FamilygridColors.cream,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        iconTheme: IconThemeData(color: FamilygridColors.mint),
        titleTextStyle: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      iconTheme: const IconThemeData(color: FamilygridColors.mint),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side:
              BorderSide(color: FamilygridColors.mint.withValues(alpha: 0.25)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FamilygridColors.mint,
          foregroundColor: FamilygridColors.deepNavy,
          disabledBackgroundColor:
              FamilygridColors.mint.withValues(alpha: 0.35),
          disabledForegroundColor: FamilygridColors.cream,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        labelStyle: const TextStyle(
          color: FamilygridColors.cream,
          fontWeight: FontWeight.w500,
        ),
        helperStyle: const TextStyle(
          color: FamilygridColors.cream,
          fontWeight: FontWeight.w500,
        ),
        errorStyle: const TextStyle(
          color: FamilygridColors.coral,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(
          color: FamilygridColors.mint,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: FamilygridColors.mint,
        suffixIconColor: FamilygridColors.mint,
        hintStyle: TextStyle(
          color: FamilygridColors.cream.withValues(alpha: 0.72),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FamilygridColors.mint),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: FamilygridColors.cream,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FamilygridColors.coral),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FamilygridColors.mint,
        linearTrackColor: surface,
      ),
      dividerTheme: DividerThemeData(
        color: FamilygridColors.mint.withValues(alpha: 0.22),
        thickness: 1,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: FamilygridColors.mint,
        selectionColor: FamilygridColors.teal,
        selectionHandleColor: FamilygridColors.mint,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 30,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.8,
        ),
        headlineSmall: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        labelLarge: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 16,
          height: 1.55,
        ),
        bodyMedium: TextStyle(
          color: FamilygridColors.cream,
          fontSize: 14,
          height: 1.5,
        ),
      ),
    );
  }
}
