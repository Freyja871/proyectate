import 'package:flutter/material.dart';

class CriphTheme {
  const CriphTheme._();

  static const _azul = Color(0xFF124DA5);
  static const _fondo = Color(0xFFF2F3F5);

  static final light = _build(highContrast: false);
  static final highContrast = _build(highContrast: true);

  static ThemeData _build({required bool highContrast}) {
    final primary = highContrast ? const Color(0xFF002451) : _azul;
    final scheme = ColorScheme.fromSeed(
      seedColor: _azul,
      primary: primary,
      surface: Colors.white,
      contrastLevel: highContrast ? 1 : 0,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: highContrast ? Colors.white : _fondo,
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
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
