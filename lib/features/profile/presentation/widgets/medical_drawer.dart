import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/criph_theme.dart';
import '../../../auth/data/nfc_access_controller.dart';
import '../../../auth/presentation/nfc_access_page.dart';
import '../../../medical_record/data/personal_workspace_storage.dart';

//menu lateral
class MedicalDrawer extends StatelessWidget {
  final String email;
  final VoidCallback onSearchPatient;
  final VoidCallback onOpenAppointments;
  final VoidCallback onOpenPersonalNotes;
  final bool isNurse;

  const MedicalDrawer({
    super.key,
    required this.email,
    required this.onSearchPatient,
    required this.onOpenAppointments,
    required this.onOpenPersonalNotes,
    this.isNurse = false,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.person_outline, color: Colors.white, size: 42),
                const SizedBox(height: 12),
                const Text(
                  'Perfil del personal',
                  style: TextStyle(color: Colors.white, fontSize: 20),
                ),
                Text(email, style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          ListTile(
            leading: Icon(Icons.person_search),
            title: Text('Buscar paciente'),
            subtitle: Text('Buscar por CURP o nombre'),
            onTap: onSearchPatient,
          ),
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('Agenda de citas'),
            subtitle: const Text('Registrar citas y dar seguimiento'),
            onTap: onOpenAppointments,
          ),
          const ListTile(
            leading: Icon(Icons.medical_information_outlined),
            title: Text('Nuevo expediente'),
            subtitle: Text('Disponible para recepción / administración'),
          ),
          if (!isNurse && NfcAccessController.supported) ...[
            ListTile(
              leading: const Icon(Icons.nfc),
              title: const Text('Acceso con tarjeta NFC'),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NfcAccessPage(),
                  ),
                );
              },
            ),
            if (NfcAccessController.instance.canLock)
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Bloquear acceso'),
                subtitle: const Text('Volver a entrar con la tarjeta'),
                onTap: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  NfcAccessController.instance.lock();
                },
              ),
          ],
          ListTile(
            leading: const Icon(Icons.note_alt_outlined),
            title: const Text('Notas personales'),
            subtitle: const Text('Abrir tus notas guardadas en este dispositivo'),
            onTap: () {
              Navigator.of(context).pop();
              onOpenPersonalNotes();
            },
          ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Apariencia'),
            subtitle: const Text('Tema y accesibilidad de color'),
            onTap: () {
              Navigator.of(context).pop();
              showCriphAppearanceSettings(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Cerrar sesión'),
            onTap: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);

              // Clear patient-search and record routes as well as the drawer.
              // AuthGate then displays LoginPage when signOut emits its event.
              navigator.popUntil((route) => route.isFirst);
              try {
                // Se borra el historial reciente, pero se conservan las notas.
                await PersonalWorkspaceStorage.clearRecentPatients();
                await Supabase.instance.client.auth.signOut();
              } catch (error) {
                if (messenger.mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('No se pudo cerrar sesión: $error')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
