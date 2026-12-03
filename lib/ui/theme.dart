import 'package:flutter/material.dart';

/// Тема приложения: Material 3, светлая и тёмная, выбор акцентного цвета.
class AppTheme {
  static const accentChoices = <String, Color>{
    'индиго': Color(0xFF5B67F1),
    'зелёный': Color(0xFF2FA96E),
    'оранжевый': Color(0xFFF08C3A),
    'розовый': Color(0xFFE8618C),
    'бирюзовый': Color(0xFF2BB3A3),
  };

  static ThemeData light(Color seed) {
    final scheme = ColorScheme.fromSeed(seedColor: seed);
    return _base(scheme, Brightness.light);
  }

  static ThemeData dark(Color seed) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );
    return _base(scheme, Brightness.dark);
  }

  static ThemeData _base(ColorScheme scheme, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        isDense: true,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
