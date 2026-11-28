import 'package:flutter/material.dart';

enum AdminProfile { patient, doctor, nursing }

class AdminProfilePicker extends StatelessWidget {
  const AdminProfilePicker({super.key});
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('¿Qué perfil deseas agregar?'),
    scrollable: true,
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Paciente', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _option(
            context,
            AdminProfile.patient,
            Icons.person_add_alt_1,
            'Agregar paciente',
            'Registrar sus datos y expediente.',
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          Text('Personal', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _option(
            context,
            AdminProfile.doctor,
            Icons.medical_services_outlined,
            'Médico',
            'Crear una cuenta para medicina.',
          ),
          _option(
            context,
            AdminProfile.nursing,
            Icons.health_and_safety_outlined,
            'Enfermería',
            'Crear una cuenta para enfermería.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
    ],
  );
  Widget _option(
    BuildContext context,
    AdminProfile profile,
    IconData icon,
    String title,
    String subtitle,
  ) => Card(
    elevation: 0,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.pop(context, profile),
    ),
  );
}
