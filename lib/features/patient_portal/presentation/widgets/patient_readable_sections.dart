import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../medical_record/models/patient_record.dart';
import '../../../medical_record/presentation/widgets/prescription_actions.dart';
import 'patient_daily_overview.dart';

class PatientMedicationDetails extends StatelessWidget {
  final PrescriptionItem item;
  const PatientMedicationDetails({super.key, required this.item});
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.medication, style: Theme.of(context).textTheme.titleMedium),
          for (final field in <(String, String?)>[
            ('Presentación o concentración', item.concentration),
            ('Cantidad por toma', item.dose),
            ('Vía de administración', item.route),
            ('Frecuencia', item.frequency),
            ('Duración', item.duration),
            ('Indicaciones especiales', item.instructions),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${field.$1}: ${field.$2?.trim().isNotEmpty == true ? field.$2 : 'No registrada'}',
              ),
            ),
        ],
      ),
    ),
  );
}

class PatientConsultationList extends StatelessWidget {
  final PatientRecord patient;
  final List<ConsultationRecord> consultations;
  const PatientConsultationList({
    super.key,
    required this.patient,
    required this.consultations,
  });
  @override
  Widget build(BuildContext context) {
    if (consultations.isEmpty) {
      return const Text('No hay consultas registradas.');
    }
    final ordered = [...consultations]
      ..sort((a, b) => b.date.compareTo(a.date));
    return Column(
      children: [
        for (final entry in ordered.asMap().entries)
          Card(
            elevation: 0,
            child: ExpansionTile(
              key: PageStorageKey(
                'patient-consultation.${patient.id}.${entry.value.id ?? '${entry.value.date.microsecondsSinceEpoch}.${entry.key}'}',
              ),
              title: Text(
                '${patientDate(entry.value.date)} · ${entry.value.reason}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${entry.value.doctorName}\n${entry.value.prescriptionItems.isEmpty ? 'Ver resumen e indicaciones' : 'Incluye medicamentos y receta'}',
              ),
              expandedAlignment: Alignment.centerLeft,
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              childrenPadding: const EdgeInsets.all(16),
              children: [
                _text(context, 'Motivo de la consulta', entry.value.reason),
                _text(context, 'Diagnóstico registrado', entry.value.diagnosis),
                _text(
                  context,
                  'Indicaciones de tu profesional',
                  entry.value.treatmentPlan.isEmpty &&
                          entry.value.prescriptionItems.isEmpty
                      ? entry.value.treatment
                      : entry.value.treatmentPlan.isEmpty
                      ? 'Sin indicaciones adicionales registradas.'
                      : entry.value.treatmentPlan,
                ),
                for (final item in entry.value.prescriptionItems)
                  PatientMedicationDetails(item: item),
                if (entry.value.prescriptionIds.isNotEmpty &&
                    entry.value.prescriptionItems.isNotEmpty)
                  PrescriptionActions(
                    patient: patient,
                    consultation: entry.value,
                  ),
                ExpansionTile(
                  key: PageStorageKey(
                    'patient-note.${entry.value.id}.${entry.key}',
                  ),
                  title: const Text('Nota clínica completa'),
                  children: [
                    _text(
                      context,
                      'Texto registrado',
                      entry.value.consultationNote,
                    ),
                  ],
                ),
                ExpansionTile(
                  key: PageStorageKey(
                    'patient-document.${entry.value.id}.${entry.key}',
                  ),
                  title: const Text('Detalles del documento'),
                  children: [
                    _text(
                      context,
                      'Consulta',
                      entry.value.id ?? 'Sin identificador',
                    ),
                    _text(
                      context,
                      'Recetas',
                      entry.value.prescriptionIds.isEmpty
                          ? 'Sin receta registrada'
                          : entry.value.prescriptionIds.join('\n'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _text(BuildContext context, String label, String value) =>
      _ConsultationText(label: label, value: value);
}

/// Read-only clinical content must size itself to its wrapped text in an
/// expanding, vertically scrollable card. Avoid EditableText/SelectableText
/// here; copying is explicit and never changes the clinical record.
class _ConsultationText extends StatelessWidget {
  const _ConsultationText({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final content = value.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar $label',
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  onPressed: content.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: value));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$label copiado.')),
                            );
                          }
                        },
                ),
              ],
            ),
            Text(
              content.isEmpty ? 'Sin información registrada' : value,
              softWrap: true,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class PatientMedications extends StatelessWidget {
  final PatientRecord patient;
  const PatientMedications({super.key, required this.patient});
  @override
  Widget build(BuildContext context) {
    final records =
        patient.consultations
            .where((c) => c.prescriptionItems.isNotEmpty)
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Prescripciones registradas. La vigencia no está confirmada en este portal. Revisa con tu profesional cuáles debes seguir usando.',
        ),
        if (records.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No hay medicamentos prescritos registrados.'),
          ),
        for (final record in records) ...[
          const SizedBox(height: 20),
          Text(
            '${patientDate(record.date)} · ${record.doctorName}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final item in record.prescriptionItems)
            PatientMedicationDetails(item: item),
          if (record.prescriptionIds.isNotEmpty)
            PrescriptionActions(patient: patient, consultation: record),
        ],
      ],
    );
  }
}

class PatientHelp extends StatelessWidget {
  final Map<String, dynamic> settings;
  const PatientHelp({super.key, required this.settings});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Cómo agendar', style: Theme.of(context).textTheme.titleLarge),
      SelectableText(
        _value(
          'como_agendar',
          'La institución aún no publica instrucciones para agendar. Consulta directamente con recepción.',
        ),
      ),
      for (final entry in <(String, String)>[
        ('citas', 'Citas'),
        ('indicaciones', 'Dudas sobre indicaciones'),
        ('soporte', 'Problemas de acceso'),
      ])
        Card(
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.$2, style: Theme.of(context).textTheme.titleMedium),
                if (_value('${entry.$1}_telefono', '').isEmpty &&
                    _value('${entry.$1}_correo', '').isEmpty)
                  const Text(
                    'Contacto pendiente de publicar por administración.',
                  ),
                for (final field in ['telefono', 'correo', 'horario'])
                  if (_value('${entry.$1}_$field', '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SelectableText(
                        '$field: ${_value('${entry.$1}_$field', '')}',
                      ),
                    ),
                if (_value('${entry.$1}_telefono', '').isNotEmpty ||
                    _value('${entry.$1}_correo', '').isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Copiar contacto'),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: [
                            for (final field in [
                              'telefono',
                              'correo',
                              'horario',
                            ])
                              _value('${entry.$1}_$field', ''),
                          ].where((s) => s.isNotEmpty).join('\n'),
                        ),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Contacto copiado.')),
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
    ],
  );
  String _value(String key, String fallback) =>
      settings[key] is String && (settings[key] as String).trim().isNotEmpty
      ? settings[key] as String
      : fallback;
}
