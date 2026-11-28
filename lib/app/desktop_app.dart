import 'package:flutter/material.dart';
import 'criph_application.dart';
import '../features/desktop_access/presentation/desktop_access_gate.dart';

class CriphDesktopApp extends StatelessWidget {
  const CriphDesktopApp({super.key});
  @override
  Widget build(BuildContext context) => CriphApplication(
    title: 'CRIPH',
    textScalePreference: 'criph.desktop.textScale',
    home: DesktopAccessGate(),
  );
}
