import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/criph_theme.dart';
import '../core/widgets/accessibility_tools.dart';

/// Shared shell for preferences that apply before and after signing in.
class CriphApplication extends StatefulWidget {
  const CriphApplication({
    super.key,
    required this.title,
    required this.textScalePreference,
    required this.home,
  });

  final String title;
  final String textScalePreference;
  final Widget home;

  @override
  State<CriphApplication> createState() => _CriphApplicationState();
}

class _CriphApplicationState extends State<CriphApplication> {
  static const _contrastPreference = 'criph.accessibility.highContrast';
  late final Future<SharedPreferences> _preferences;
  double? _textScale;
  bool? _highContrast;

  @override
  void initState() {
    super.initState();
    _preferences = SharedPreferences.getInstance();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final preferences = await _preferences;
      final storedScale = preferences.getDouble(widget.textScalePreference);
      final storedContrast = preferences.getBool(_contrastPreference);
      if (!mounted) return;
      setState(() {
        _textScale ??= accessibilityTextScales.contains(storedScale)
            ? storedScale
            : 1;
        _highContrast ??= storedContrast ?? false;
      });
    } catch (error) {
      debugPrint(
        'No se pudieron leer las preferencias de accesibilidad: $error',
      );
    }
  }

  Future<void> _save(Future<bool> Function(SharedPreferences) write) async {
    try {
      await write(await _preferences);
    } catch (error) {
      debugPrint(
        'No se pudieron guardar las preferencias de accesibilidad: $error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = _textScale ?? 1.0;
    final contrast = _highContrast ?? false;
    return MaterialApp(
      title: widget.title,
      debugShowCheckedModeBanner: false,
      theme: contrast ? CriphTheme.highContrast : CriphTheme.light,
      highContrastTheme: CriphTheme.highContrast,
      home: widget.home,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: scale == 1 ? 0 : scale,
        child: Overlay.wrap(
          child: AccessibilityTools(
            textScale: scale,
            highContrast: contrast,
            onTextScaleChanged: (value) {
              setState(() => _textScale = value);
              _save(
                (preferences) =>
                    preferences.setDouble(widget.textScalePreference, value),
              );
            },
            onContrastChanged: (value) {
              setState(() => _highContrast = value);
              _save(
                (preferences) =>
                    preferences.setBool(_contrastPreference, value),
              );
            },
            child: child!,
          ),
        ),
      ),
    );
  }
}
