import 'package:flutter/material.dart';

import '../../models/patient_record.dart';

class PatientIdentityPanel extends StatelessWidget {
  final PatientRecord patient;

  const PatientIdentityPanel({super.key, required this.patient});

  @override
  Widget build(BuildContext context) {
    final age = patient.age;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              patient.name,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 28),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _IdentityField(label: 'CURP', value: patient.curp),
                _IdentityField(
                  label: 'Edad',
                  value: age == null ? 'Sin dato' : '$age años',
                ),
                _IdentityField(
                  label: 'Sexo biológico',
                  value: patient.biologicalSex ?? 'Sin dato',
                ),
                _IdentityField(
                  label: 'Tipo de sangre',
                  value: patient.bloodType ?? 'Sin dato',
                ),
                _IdentityField(
                  label: 'Contacto de emergencia',
                  value: patient.emergencyContact ?? 'Sin dato',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Alergias',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            if (patient.allergies.isEmpty)
              const Text('Sin alergias registradas')
            else
              ...patient.allergies.map(
                (allergy) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber, color: Colors.deepOrange),
                    const SizedBox(width: 6),
                    Expanded(child: Text(allergy)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IdentityField extends StatelessWidget {
  final String label;
  final String value;

  const _IdentityField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}
