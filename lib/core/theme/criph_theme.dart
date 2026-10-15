import 'package:flutter/material.dart';

class CriphTheme {
  const CriphTheme._();

  static const _azul = Color(0xFF124DA5);
  static const _fondo = Color(0xFFF2F3F5);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: _azul,
      primary: _azul,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _fondo,
      appBarTheme: const AppBarTheme(
        backgroundColor: _azul,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 3,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }
}
