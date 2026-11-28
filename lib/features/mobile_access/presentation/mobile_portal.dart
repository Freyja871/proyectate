import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/pages/patient_home_page.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';

/// The patients release does not import staff management or clinical entry pages.
class MobilePortal extends StatelessWidget {
  const MobilePortal({
    super.key,
    required this.account,
    required this.onSignOut,
    required this.onLock,
    this.onNfcSettings,
    this.homeNotice,
    this.onChangePassword,
  });
  final MobileAccount account;
  final VoidCallback onSignOut, onLock;
  final VoidCallback? onNfcSettings;
  final Widget? homeNotice;
  final VoidCallback? onChangePassword;

  @override
  Widget build(BuildContext context) =>
      account.patientOnly && account.role == 'paciente'
      ? PatientHomePage(
          key: ValueKey('${account.id}.${account.organizationId}'),
          organizationId: account.organizationId,
          onNfcSettings: onNfcSettings,
          homeNotice: homeNotice,
          onChangePassword: onChangePassword,
          onLock: onLock,
        )
      : Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Esta cuenta de personal debe entrar en CRIPH Profesional.',
                ),
                TextButton(
                  onPressed: onSignOut,
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        );
}
