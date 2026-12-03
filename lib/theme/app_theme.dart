import 'package:flutter/material.dart';

ThemeData buildAppTheme() {
  const background = Color(0xFF0D1118);
  const surface = Color(0xFF151B24);
  const mint = Color(0xFF9DEDCB);
  const border = Color(0xFF2A3442);
  final colors =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: mint,
        onPrimary: const Color(0xFF103227),
        secondary: const Color(0xFFAFCAFF),
        tertiary: const Color(0xFFF9CCA2),
        surface: background,
        surfaceContainerLow: surface,
        surfaceContainer: const Color(0xFF1A222E),
        surfaceContainerHigh: const Color(0xFF202A37),
        onSurface: const Color(0xFFF2F6FB),
        onSurfaceVariant: const Color(0xFFAFBACC),
        outline: const Color(0xFF8290A2),
        outlineVariant: border,
      );
  final base = ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    useMaterial3: true,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(13));
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: border),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.35,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.55,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.4,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
        fontSize: 19,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: shape,
        side: const BorderSide(color: border),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: mint, width: 1.5),
      ),
    ),
    dividerTheme: const DividerThemeData(color: border),
  );
}
