import 'package:flutter/material.dart';

import '../core/theme/criph_theme.dart';
import '../features/auth/presentation/auth_gate.dart';

class CriphApp extends StatelessWidget {
  const CriphApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = CriphThemeController.instance;
    return AnimatedBuilder(
      animation: appearance,
      builder: (context, _) => MaterialApp(
        title: 'CRIPH',
        debugShowCheckedModeBanner: false,
        theme: CriphTheme.forRole(
          role: appearance.role,
          brightness: Brightness.light,
          colorBlindMode: appearance.colorBlindMode,
        ),
        darkTheme: CriphTheme.forRole(
          role: appearance.role,
          brightness: Brightness.dark,
          colorBlindMode: appearance.colorBlindMode,
        ),
        themeMode: appearance.themeMode,
        home: const AuthGate(),
      ),
    );
  }
}
