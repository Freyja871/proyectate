import 'package:flutter/material.dart';
import 'criph_application.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/mobile_access_gate.dart';

class CriphPatientApp extends StatelessWidget {
  const CriphPatientApp({super.key});
  @override
  Widget build(BuildContext context) => CriphApplication(
    title: 'CRIPH Pacientes',
    textScalePreference: 'criph.patient.textScale',
    home: const MobileAccessGate(),
  );
}
