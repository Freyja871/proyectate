import 'package:flutter/material.dart';

import '../core/theme/criph_theme.dart';
import '../features/auth/presentation/auth_gate.dart';

class CriphApp extends StatelessWidget {
  const CriphApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRIPH',
      debugShowCheckedModeBanner: false,
      theme: CriphTheme.light,
      home: const AuthGate(),
    );
  }
}
