import 'package:flutter/material.dart';

import '../../models/patient_portal_data.dart';

String patientDate(DateTime value, {bool includeTime = false}) {
  final date = value.toLocal();
  final day =
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
  return includeTime
      ? '$day a las ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}'
      : day;
}

class PatientDailyOverview extends StatelessWidget {
  final PatientPortalData data;
  final ValueChanged<int> onOpenPanel;
  const PatientDailyOverview({
    super.key,
    required this.data,
    required this.onOpenPanel,
  });

  @override
  Widget build(BuildContext context) {
    final upcoming = data.appointments.where((a) => a.upcoming).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final consultations = [...data.patient.consultations]
      ..sort((a, b) => b.date.compareTo(a.date));
    final next = upcoming.isEmpty ? null : upcoming.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tu salud a la mano',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              next == null
                  ? 'No tienes próximas citas programadas.'
                  : 'Tu próxima cita: ${patientDate(next.scheduledAt, includeTime: true)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (next == null)
              TextButton(
                onPressed: () => onOpenPanel(7),
                child: const Text('Cómo agendar una cita'),
              ),
            if (next != null)
              Text('${next.reason} · ${next.doctorName} · ${next.statusLabel}'),
            const SizedBox(height: 8),
            if (consultations.isNotEmpty)
              Text(
                consultations.isEmpty
                    ? 'Aún no hay consultas registradas.'
                    : 'Última consulta: ${patientDate(consultations.first.date)}',
              ),
            if (data.patient.latestVitals != null)
              Text(
                data.patient.latestVitals == null
                    ? 'Aún no hay mediciones registradas.'
                    : 'Última medición: ${patientDate(data.patient.latestVitals!.measuredAt, includeTime: true)}',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => onOpenPanel(6),
                  icon: const Icon(Icons.medication_outlined),
                  label: const Text('Mis medicamentos'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onOpenPanel(3),
                  icon: const Icon(Icons.event_outlined),
                  label: const Text('Ver mis citas'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onOpenPanel(1),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Consultas y recetas'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onOpenPanel(2),
                  icon: const Icon(Icons.monitor_heart_outlined),
                  label: const Text('Mis mediciones'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
