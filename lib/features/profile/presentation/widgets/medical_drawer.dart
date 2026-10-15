import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

//menu lateral
class MedicalDrawer extends StatelessWidget {
  final String email;
  final VoidCallback onSearchPatient;
  final VoidCallback onOpenAppointments;

  const MedicalDrawer({
    super.key,
    required this.email,
    required this.onSearchPatient,
    required this.onOpenAppointments,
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
          const ListTile(
            leading: Icon(Icons.settings_outlined),
            title: Text('Configuración'),
            subtitle: Text('Pendiente de implementar'),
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
