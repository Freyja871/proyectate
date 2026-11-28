import 'package:flutter/material.dart';

import '../../../medical_record/models/patient_record.dart';
import 'patient_readable_sections.dart';

class PatientMedicalHistorySection extends StatefulWidget {
  final PatientRecord patient;
  const PatientMedicalHistorySection({super.key, required this.patient});

  @override
  State<PatientMedicalHistorySection> createState() =>
      _PatientMedicalHistorySectionState();
}

class _PatientMedicalHistorySectionState
    extends State<PatientMedicalHistorySection> {
  final _search = TextEditingController();
  bool _onlyPrescriptions = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final filtered = widget.patient.consultations.where((item) {
      final date = item.date.toLocal();
      final text =
          '${item.reason} ${item.doctorName} ${item.diagnosis} '
          '${item.treatment} ${item.consultationNote} '
          '${item.prescriptionItems.map((p) => p.medication).join(' ')} '
          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
      return (!_onlyPrescriptions || item.prescriptionItems.isNotEmpty) &&
          text.toLowerCase().contains(query);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Buscar en mis consultas',
            hintText: 'Médico, medicamento, motivo o fecha',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        FilterChip(
          label: const Text('Solo consultas con medicamentos'),
          selected: _onlyPrescriptions,
          onSelected: (value) => setState(() => _onlyPrescriptions = value),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            '${filtered.length} de ${widget.patient.consultations.length} consultas',
          ),
        ),
        if (filtered.isEmpty && widget.patient.consultations.isNotEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'No hay consultas que coincidan. Prueba otro texto o quita el filtro.',
            ),
          )
        else
          PatientConsultationList(
            patient: widget.patient,
            consultations: filtered,
          ),
      ],
    );
  }
}
