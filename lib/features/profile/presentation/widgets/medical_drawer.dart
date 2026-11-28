import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../admin/presentation/pages/patient_management_page.dart';
import '../../../admin/data/admin_patient_repository.dart';

//menu lateral
class MedicalDrawer extends StatelessWidget {
  final String email;
  final VoidCallback onSearchPatient;
  final VoidCallback onOpenAppointments;
  final bool isNurse;

  const MedicalDrawer({
    super.key,
    required this.email,
    required this.onSearchPatient,
    required this.onOpenAppointments,
    this.isNurse = false,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.person_outline,
                    color: Colors.white,
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Perfil del personal',
                    style: TextStyle(color: Colors.white, fontSize: 20),
                  ),
                  Text(
                    email,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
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
          if (!isNurse)
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('Añadir paciente'),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push<bool>(
                  MaterialPageRoute(
                    builder: (_) => PatientPanel1FormPage(
                      organizationFuture: AdminPatientRepository(
                        Supabase.instance.client,
                      ).getOrganizationId(role: 'medico'),
                    ),
                  ),
                );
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
