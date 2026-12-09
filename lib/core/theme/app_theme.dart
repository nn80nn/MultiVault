import 'package:flutter/material.dart';
import 'shell_controls.dart';

class AppTheme {
  AppTheme._();

  static const _seedColor = Color(0xFF355D49);

  static ThemeData get lightTheme {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.light,
        ).copyWith(
          surface: const Color(0xfffaf8ee),
          primary: const Color(0xff345a46),
          secondary: const Color(0xff56633d),
          secondaryContainer: const Color(0xffe4e6cc),
          surfaceContainerLow: const Color(0xfff3f2e4),
          surfaceContainerHighest: const Color(0xffe4e7d8),
          outlineVariant: const Color(0xffccd2bd),
        );
    return _buildTheme(colorScheme);
  }

  static ThemeData get darkTheme {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
        ).copyWith(
          surface: const Color(0xff14231e),
          primary: const Color(0xffbbd6a2),
          secondary: const Color(0xffc1c99b),
          secondaryContainer: const Color(0xff374b38),
          surfaceContainerLow: const Color(0xff1d3027),
          surfaceContainerHighest: const Color(0xff314438),
          outlineVariant: const Color(0xff4b5e4d),
        );
    return _buildTheme(colorScheme);
  }

  static ThemeData _buildTheme(ColorScheme colorScheme) {
    final base = ThemeData(colorScheme: colorScheme).textTheme;
    final textTheme = base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(fontFamily: 'serif'),
      headlineSmall: base.headlineSmall?.copyWith(fontFamily: 'serif'),
    );
    final controls = ShellControls(colorScheme);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
          fontFamily: 'serif',
          fontWeight: FontWeight.w600,
        ),
        centerTitle: false,
        backgroundColor: colorScheme.surfaceContainerLow,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: controls.primary),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: controls.primary.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 52)),
          backgroundColor: WidgetStatePropertyAll(colorScheme.primary),
          foregroundColor: WidgetStatePropertyAll(colorScheme.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(style: controls.secondary),
      textButtonTheme: TextButtonThemeData(style: controls.secondary),
      iconButtonTheme: IconButtonThemeData(style: controls.tool),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      chipTheme: ChipThemeData(
        selectedColor: colorScheme.secondaryContainer,
        checkmarkColor: colorScheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.primary,
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
    );
  }
}
