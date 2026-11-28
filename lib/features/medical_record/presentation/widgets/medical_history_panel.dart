import 'package:flutter/material.dart';

import '../../models/patient_record.dart';
import 'prescription_actions.dart';

class MedicalHistoryPanel extends StatelessWidget {
  final PatientRecord patient;
  final List<ConsultationRecord> consultations;

  const MedicalHistoryPanel({
    super.key,
    required this.patient,
    required this.consultations,
  });

  @override
  Widget build(BuildContext context) {
    if (consultations.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('No hay consultas registradas.'),
        ),
      );
    }

    final ordered = [...consultations]
      ..sort((a, b) => b.date.compareTo(a.date));

    return Column(
      children: ordered.asMap().entries.map((entry) {
        final consultation = entry.value;
        final date = consultation.date;
        final formattedDate =
            '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';
        final vitals = consultation.vitals;
        final weight = vitals?.weightKg?.toStringAsFixed(1) ?? '—';
        final pressure = vitals?.bloodPressure ?? 'Sin registro';
        final temperature = vitals?.temperatureC?.toStringAsFixed(1) ?? '—';

        return Card(
          child: ExpansionTile(
            key: PageStorageKey(
              'history.${patient.id ?? patient.curp}.${consultation.id ?? '${date.microsecondsSinceEpoch}.${entry.key}'}',
            ),
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                Icons.medical_information_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              '$formattedDate · ${consultation.reason}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Peso: $weight kg  ·  Presión: $pressure  ·  Temp: $temperature °C',
            ),
            childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            children: [
              if (consultation.id != null)
                _HistoryItem(label: 'ID de consulta', value: consultation.id!),
              _HistoryItem(label: 'Médico', value: consultation.doctorName),
              if (consultation.prescriptionIds.isNotEmpty)
                _HistoryItem(
                  label: consultation.prescriptionIds.length == 1
                      ? 'ID de receta'
                      : 'IDs de receta',
                  value: consultation.prescriptionIds.join('\n'),
                ),
              if (consultation.prescriptionIds.isNotEmpty &&
                  consultation.prescriptionItems.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: PrescriptionActions(
                    patient: patient,
                    consultation: consultation,
                  ),
                ),
              _HistoryItem(label: 'Diagnóstico', value: consultation.diagnosis),
              _HistoryItem(
                label: consultation.prescriptionIds.isEmpty
                    ? 'Plan / receta de esta consulta'
                    : 'Tratamiento / receta',
                value: consultation.treatment,
              ),
              _HistoryItem(
                label: 'Notas de la consulta',
                value: consultation.consultationNote,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _HistoryItem extends StatelessWidget {
  final String label;
  final String value;

  const _HistoryItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 3),
            Text(value),
          ],
        ),
      ),
    );
  }
}
