import 'package:flutter/material.dart';

class PatientSummaryCard extends StatelessWidget {
  const PatientSummaryCard({
    super.key,
    required this.name,
    this.email,
    this.phone,
    this.dateOfBirth,
    this.gender,
  });

  final String name;
  final String? email;
  final String? phone;
  final String? dateOfBirth;
  final String? gender;

  @override
  Widget build(BuildContext context) {
    final details = <(String, String?)>[
      ('Correo electrónico', email),
      ('Teléfono', phone),
      ('Fecha de nacimiento', dateOfBirth),
      ('Género', gender),
    ].where((detail) => detail.$2?.trim().isNotEmpty ?? false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Información del paciente',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  child: Text(
                    name.trim().isEmpty
                        ? '?'
                        : name.trim().substring(0, 1).toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            ...details.map(
              (detail) => Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _PatientDetail(label: detail.$1, value: detail.$2!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientDetail extends StatelessWidget {
  const _PatientDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 500) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              SelectableText(value),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(child: SelectableText(value)),
          ],
        );
      },
    );
  }
}
