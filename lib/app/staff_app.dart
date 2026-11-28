import 'package:flutter/material.dart';
import 'criph_application.dart';
import 'package:aprendiendo_flutter/features/staff_access/presentation/staff_access_gate.dart';

class CriphStaffApp extends StatelessWidget {
  const CriphStaffApp({super.key});
  @override
  Widget build(BuildContext context) => CriphApplication(
    title: 'CRIPH Profesional',
    textScalePreference: 'criph.professional.textScale',
    home: const StaffAccessGate(),
  );
}
