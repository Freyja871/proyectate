import 'package:flutter/foundation.dart';
import 'desktop_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:aprendiendo_flutter/app/patient_app.dart';
import 'package:aprendiendo_flutter/app/staff_app.dart';

/// Windows has one unified entry. Android keeps its separate patient/staff flavors.
class CriphApp extends StatelessWidget {
  const CriphApp({super.key});
  @override
  Widget build(BuildContext context) =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows
      ? const CriphDesktopApp()
      : appFlavor != 'professional' &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android
      ? const CriphPatientApp()
      : const CriphStaffApp();
}
