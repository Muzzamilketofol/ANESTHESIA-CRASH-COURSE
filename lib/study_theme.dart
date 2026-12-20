import 'package:flutter/material.dart';

ThemeData buildStudyTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF086B5D),
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFF8ADBC6) : const Color(0xFF096458),
        onPrimary: dark ? const Color(0xFF082D26) : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF173D35)
            : const Color(0xFFDCEFE8),
        onPrimaryContainer: dark
            ? const Color(0xFFC8F2E4)
            : const Color(0xFF103F36),
        surface: dark ? const Color(0xFF172625) : const Color(0xFFFFFFFF),
        onSurface: dark ? const Color(0xFFEBF3F1) : const Color(0xFF162924),
        onSurfaceVariant: dark
            ? const Color(0xFFB4C7C1)
            : const Color(0xFF49605A),
        outlineVariant: dark
            ? const Color(0xFF3C514D)
            : const Color(0xFFD9E4E0),
        surfaceContainerLowest: dark
            ? const Color(0xFF101D1B)
            : const Color(0xFFF5F8F7),
        surfaceContainerLow: dark
            ? const Color(0xFF1D2E2B)
            : const Color(0xFFEDF4F1),
        surfaceContainer: dark
            ? const Color(0xFF243733)
            : const Color(0xFFE6EFEB),
      );
  final base = ThemeData(
    fontFamily: 'Inter',
    useMaterial3: true,
    colorScheme: colors,
  );
  final inter = base.textTheme;
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: colors.outlineVariant),
  );

  return base.copyWith(
    primaryColor: colors.primary,
    cardColor: colors.surface,
    scaffoldBackgroundColor: colors.surfaceContainerLowest,
    textTheme: inter.copyWith(
      headlineLarge: inter.headlineLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -1.3,
      ),
      headlineMedium: inter.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.8,
      ),
      headlineSmall: inter.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.55,
      ),
      titleLarge: inter.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: inter.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surfaceContainerLowest,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: inter.titleLarge?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      enabledBorder: outline,
      border: outline,
      focusedBorder: outline.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        side: BorderSide(color: colors.outlineVariant),
        shape: buttonShape,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: colors.surface,
      indicatorColor: colors.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(inter.labelMedium),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
