import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'liquid_tokens.dart';

/// Builds explicit edge-to-edge system bar icon styles for Light/Dark modes.
SystemUiOverlayStyle squidkitSystemOverlayStyle(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: isDark
        ? Brightness.light
        : Brightness.dark,
  );
}

/// Builds Squidkit's Liquid Expressive [ThemeData] for Light or Dark mode.
ThemeData buildAppTheme({
  required Brightness brightness,
  required LiquidAccent accent,
}) {
  final tokens = brightness == Brightness.dark
      ? LiquidTokens.dark(accent)
      : LiquidTokens.light(accent);

  final baseText = GoogleFonts.plusJakartaSansTextTheme(
    brightness == Brightness.dark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme,
  );

  final textTheme = baseText.copyWith(
    displayLarge: baseText.displayLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: (baseText.displayLarge?.fontSize ?? 57) * -0.03,
      color: tokens.textPrimary,
    ),
    displayMedium: baseText.displayMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: (baseText.displayMedium?.fontSize ?? 45) * -0.03,
      color: tokens.textPrimary,
    ),
    displaySmall: baseText.displaySmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: (baseText.displaySmall?.fontSize ?? 36) * -0.03,
      color: tokens.textPrimary,
    ),
    headlineLarge: baseText.headlineLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: (baseText.headlineLarge?.fontSize ?? 32) * -0.03,
      color: tokens.textPrimary,
    ),
    headlineMedium: baseText.headlineMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: (baseText.headlineMedium?.fontSize ?? 28) * -0.03,
      color: tokens.textPrimary,
    ),
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: (baseText.headlineSmall?.fontSize ?? 24) * -0.02,
      color: tokens.textPrimary,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
    ),
    titleMedium: baseText.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
    ),
    titleSmall: baseText.titleSmall?.copyWith(
      fontWeight: FontWeight.w500,
      color: tokens.textSecondary,
    ),
    bodyLarge: baseText.bodyLarge?.copyWith(color: tokens.textPrimary),
    bodyMedium: baseText.bodyMedium?.copyWith(color: tokens.textPrimary),
    bodySmall: baseText.bodySmall?.copyWith(color: tokens.textSecondary),
    labelLarge: baseText.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
    ),
    labelMedium: baseText.labelMedium?.copyWith(
      fontWeight: FontWeight.w500,
      color: tokens.textSecondary,
    ),
    labelSmall: baseText.labelSmall?.copyWith(
      fontWeight: FontWeight.w500,
      color: tokens.textSecondary,
    ),
  );

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: tokens.accent,
    onPrimary: tokens.onAccent,
    secondary: tokens.secondary,
    onSecondary: tokens.textPrimary,
    error: const Color(0xFFE5484D),
    onError: Colors.white,
    surface: tokens.elevated,
    onSurface: tokens.textPrimary,
    surfaceContainerLowest: tokens.canvas,
    surfaceContainerLow: tokens.elevated,
    surfaceContainer: tokens.secondary,
    surfaceContainerHigh: tokens.secondary,
    surfaceContainerHighest: tokens.secondary,
    outline: Colors.transparent,
    outlineVariant: Colors.transparent,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: tokens.canvas,
    textTheme: textTheme,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: Colors.transparent,
    extensions: [tokens],
    iconTheme: IconThemeData(color: tokens.textPrimary, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: tokens.textPrimary,
      systemOverlayStyle: squidkitSystemOverlayStyle(brightness),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: tokens.accent,
        foregroundColor: tokens.onAccent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.elevated,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(tokens.radiusLarge),
        ),
      ),
    ),
  );
}
