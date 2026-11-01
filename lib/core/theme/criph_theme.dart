import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CriphTheme {
  const CriphTheme._();

  static const _medico = Color(0xFF12385B);
  static const _enfermeria = Color(0xFF008B95);
  static const _admin = Color(0xFF124DA5);
  static const _daltonismo = Color(0xFF0072B2);

  static ThemeData forRole({
    required String? role,
    required Brightness brightness,
    required bool colorBlindMode,
  }) {
    final seedColor = colorBlindMode
        ? _daltonismo
        : switch (role) {
            'enfermeria' => _enfermeria,
            'medico' => _medico,
            _ => _admin,
          };
    final scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      surface: brightness == Brightness.dark
          ? const Color(0xFF171E26)
          : Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF10161D)
          : const Color(0xFFF2F3F5),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: brightness == Brightness.dark ? 0 : 1,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: scheme.surface,
      ),
    );
  }

  static Color appointmentStatusColor(
    String status, {
    required bool colorBlindMode,
    required Brightness brightness,
  }) {
    if (colorBlindMode) {
      return switch (status) {
        'programada' => const Color(0xFF0072B2),
        'confirmada' => const Color(0xFFE69F00),
        'atendida' => const Color(0xFF009E73),
        'cancelada' => const Color(0xFFD55E00),
        'no_asistio' => const Color(0xFFCC79A7),
        _ => const Color(0xFF555555),
      };
    }
    if (brightness == Brightness.dark) {
      return switch (status) {
        'programada' => const Color(0xFF90CAF9),
        'confirmada' => const Color(0xFFE1BEE7),
        'atendida' => const Color(0xFFA5D6A7),
        'cancelada' => const Color(0xFFEF9A9A),
        'no_asistio' => const Color(0xFFFFCC80),
        _ => const Color(0xFFCFD8DC),
      };
    }
    return switch (status) {
      'programada' => const Color(0xFF1565C0),
      'confirmada' => const Color(0xFF6A1B9A),
      'atendida' => const Color(0xFF2E7D32),
      'cancelada' => const Color(0xFFC62828),
      'no_asistio' => const Color(0xFFEF6C00),
      _ => const Color(0xFF455A64),
    };
  }
}

class CriphThemeController extends ChangeNotifier {
  CriphThemeController._();

  static final instance = CriphThemeController._();

  String? _userId;
  String? _role;
  bool _darkMode = false;
  bool _colorBlindMode = false;

  String? get role => _role;
  ThemeMode get themeMode => _darkMode ? ThemeMode.dark : ThemeMode.light;
  bool get darkMode => _darkMode;
  bool get colorBlindMode => _colorBlindMode;

  void setRole(String? role) {
    final normalizedRole = role?.toLowerCase();
    if (_role == normalizedRole) return;
    _role = normalizedRole;
    notifyListeners();
  }

  Future<void> loadForUser(String? userId) async {
    if (_userId == userId) return;
    _userId = userId;
    _darkMode = false;
    _colorBlindMode = false;
    notifyListeners();
    if (userId == null) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      if (_userId != userId) return;
      _darkMode = preferences.getBool('appearance_dark_$userId') ?? false;
      _colorBlindMode =
          preferences.getBool('appearance_color_blind_$userId') ?? false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setDarkMode(bool enabled) async {
    _darkMode = enabled;
    notifyListeners();
    final userId = _userId;
    if (userId == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('appearance_dark_$userId', enabled);
  }

  Future<void> setColorBlindMode(bool enabled) async {
    _colorBlindMode = enabled;
    notifyListeners();
    final userId = _userId;
    if (userId == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('appearance_color_blind_$userId', enabled);
  }
}

Future<void> showCriphAppearanceSettings(BuildContext context) async {
  final controller = CriphThemeController.instance;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Apariencia'),
      content: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Modo nocturno'),
              value: controller.darkMode,
              onChanged: controller.setDarkMode,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Paleta para daltonismo'),
              subtitle: const Text('Colores distinguibles y etiquetas claras'),
              value: controller.colorBlindMode,
              onChanged: controller.setColorBlindMode,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
      ],
    ),
  );
}
