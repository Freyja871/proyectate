import 'package:flutter/material.dart';

import '../../../medical_record/models/patient_record.dart';

class VitalsPanel extends StatelessWidget {
  final VitalSigns? vitals;

  const VitalsPanel({super.key, required this.vitals});

  @override
  Widget build(BuildContext context) {
    final values = vitals;
    if (values == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('No hay signos vitales registrados.'),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 28,
          runSpacing: 18,
          children: [
            SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Última medición: ${values.measuredAt.toLocal().day.toString().padLeft(2, '0')}/${values.measuredAt.toLocal().month.toString().padLeft(2, '0')}/${values.measuredAt.toLocal().year} ${values.measuredAt.toLocal().hour.toString().padLeft(2, '0')}:${values.measuredAt.toLocal().minute.toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (DateUtils.dateOnly(
                    values.measuredAt.toLocal(),
                  ).isBefore(DateUtils.dateOnly(DateTime.now())))
                    const Text('Medición anterior'),
                  Text('Registrada por: ${values.recordedByName}'),
                ],
              ),
            ),
            _VitalValue(label: 'Peso', value: _number(values.weightKg, ' kg')),
            _VitalValue(
              label: 'Estatura',
              value: _number(values.heightCm, ' cm'),
            ),
            _VitalValue(label: 'Presión arterial', value: values.bloodPressure),
            _VitalValue(
              label: 'Temperatura',
              value: _number(values.temperatureC, ' °C'),
            ),
            _VitalValue(
              label: 'Saturación de oxígeno',
              value: values.oxygenSaturation == null
                  ? 'Sin registro'
                  : '${values.oxygenSaturation}%',
            ),
          ],
        ),
      ),
    );
  }

  String _number(num? value, String suffix) =>
      value == null ? 'Sin registro' : '${value.toString()}$suffix';
}

class VitalSignsHistoryPanel extends StatelessWidget {
  final List<VitalSigns> history;

  const VitalSignsHistoryPanel({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('No hay tomas de signos vitales registradas.'),
        ),
      );
    }

    return Column(
      children: history.map((vitals) {
        final date = vitals.measuredAt.toLocal();
        final timestamp =
            '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year} '
            '${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.monitor_heart_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        timestamp,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 20,
                  runSpacing: 10,
                  children: [
                    _HistoryValue(
                      label: 'Peso',
                      value: _number(vitals.weightKg, ' kg'),
                    ),
                    _HistoryValue(
                      label: 'Estatura',
                      value: _number(vitals.heightCm, ' cm'),
                    ),
                    _HistoryValue(
                      label: 'Presión',
                      value: vitals.bloodPressure,
                    ),
                    _HistoryValue(
                      label: 'Temperatura',
                      value: _number(vitals.temperatureC, ' °C'),
                    ),
                    _HistoryValue(
                      label: 'Saturación',
                      value: vitals.oxygenSaturation == null
                          ? 'Sin registro'
                          : '${vitals.oxygenSaturation}%',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (vitals.consultationId == null) ...[
                  const Text('Origen: Registro independiente de enfermería'),
                  const SizedBox(height: 4),
                  Text('Registrado por: ${vitals.recordedByName}'),
                ] else ...[
                  const Text('Origen: Consulta médica'),
                  const SizedBox(height: 4),
                  Text('ID de consulta: ${vitals.consultationId}'),
                  if (vitals.consultationDoctorName != null) ...[
                    const SizedBox(height: 4),
                    Text('Médico: ${vitals.consultationDoctorName}'),
                  ],
                  const SizedBox(height: 4),
                  Text('Registrado por: ${vitals.recordedByName}'),
                  const SizedBox(height: 4),
                  if (vitals.prescriptionIds.isNotEmpty)
                    Text(
                      '${vitals.prescriptionIds.length == 1 ? 'ID de receta' : 'IDs de receta'}: '
                      '${vitals.prescriptionIds.join(', ')}',
                    )
                  else
                    const Text('Plan / receta asociado a esta consulta.'),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  String _number(num? value, String suffix) =>
      value == null ? 'Sin registro' : '${value.toString()}$suffix';
}

class _HistoryValue extends StatelessWidget {
  final String label;
  final String value;

  const _HistoryValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 145,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text(value, style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );
}

class _VitalValue extends StatelessWidget {
  final String label;
  final String value;

  const _VitalValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
