import 'package:flutter/material.dart';
import '../../data/admin_directory_repository.dart';

class AdminProfileCard extends StatelessWidget {
  const AdminProfileCard({
    super.key,
    required this.profile,
    required this.onEditPatient,
    required this.onPatientAccess,
    required this.onReplaceNfc,
  });
  final AdminDirectoryProfile profile;
  final VoidCallback onEditPatient, onPatientAccess, onReplaceNfc;
  IconData get _icon => switch (profile.role) {
    'medico' => Icons.medical_services_outlined,
    'enfermeria' => Icons.health_and_safety_outlined,
    'admin' => Icons.admin_panel_settings_outlined,
    'laboratorio' => Icons.science_outlined,
    'recepcion' => Icons.support_agent_outlined,
    _ => Icons.person_outline,
  };
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(child: Icon(_icon)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name.isEmpty
                          ? 'Sin nombre registrado'
                          : profile.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Chip(
                          label: Text(profile.roleLabel),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          label: Text(profile.active ? 'Activo' : 'Inactivo'),
                          visualDensity: VisualDensity.compact,
                        ),
                        if (profile.isPatient)
                          Chip(
                            label: Text(
                              !profile.hasAccount
                                  ? 'Sin cuenta'
                                  : profile.pending
                                  ? 'Pendiente de activar'
                                  : 'Cuenta registrada',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(profile.email.isEmpty ? 'Sin correo registrado' : profile.email),
          if (profile.employeeNumber.isNotEmpty)
            Text('Número de empleado: ${profile.employeeNumber}'),
          if (profile.specialty.isNotEmpty)
            Text('Especialidad / área: ${profile.specialty}'),
          if (profile.license.isNotEmpty)
            Text('Cédula profesional: ${profile.license}'),
          if (profile.isPatient) ...[
            if (profile.curp.isNotEmpty) Text('CURP: ${profile.curp}'),
            if (profile.birthDate != null)
              Text('Nacimiento: ${profile.birthDate}'),
            if (profile.bloodType?.isNotEmpty == true)
              Text('Sangre: ${profile.bloodType}'),
            if (profile.patientId == null)
              const Text('Cuenta de paciente sin expediente vinculado.'),
          ],
          // Both patient identity and an actual expediente are required. Staff
          // cards never instantiate any NFC/access/edit-patient control.
          if (profile.isPatient && profile.patientId != null)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                children: [
                  IconButton(
                    tooltip: 'Cambiar NFC',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed:
                        profile.canManagePatient &&
                            profile.hasAccount &&
                            !profile.pending
                        ? onReplaceNfc
                        : null,
                  ),
                  IconButton(
                    tooltip: 'Acceso del paciente',
                    icon: const Icon(Icons.manage_accounts_outlined),
                    onPressed: profile.canManagePatient
                        ? onPatientAccess
                        : null,
                  ),
                  IconButton(
                    tooltip: 'Editar paciente',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: profile.canManagePatient ? onEditPatient : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
