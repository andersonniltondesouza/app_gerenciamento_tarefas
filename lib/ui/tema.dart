import 'package:flutter/material.dart';

class Tema {
  static const semente = Color(0xFF8B7CF6);

  static ThemeData get escuro => _base(ColorScheme.fromSeed(
        seedColor: semente,
        brightness: Brightness.dark,
        surface: const Color(0xFF111118),
      ));

  static ThemeData get claro => _base(ColorScheme.fromSeed(
        seedColor: semente,
        brightness: Brightness.light,
        surface: const Color(0xFFF7F6FB),
      ));

  static ThemeData _base(ColorScheme cores) {
    final arredondado =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    return ThemeData(
      useMaterial3: true,
      colorScheme: cores,
      scaffoldBackgroundColor: cores.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: cores.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cores.surfaceContainer,
        shape: arredondado,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cores.surfaceContainerHighest.withValues(alpha: 0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide.none,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: arredondado,
        backgroundColor: cores.primary,
        foregroundColor: cores.onPrimary,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cores.surfaceContainerLow,
        showDragHandle: true,
      ),
    );
  }
}
