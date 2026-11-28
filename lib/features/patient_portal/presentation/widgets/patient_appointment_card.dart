import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/patient_portal_data.dart';
import 'patient_daily_overview.dart';
import 'patient_exports.dart';

class PatientAppointmentCard extends StatefulWidget {
  final PatientAppointment appointment;
  const PatientAppointmentCard({super.key, required this.appointment});
  @override
  State<PatientAppointmentCard> createState() => _PatientAppointmentCardState();
}

class _PatientAppointmentCardState extends State<PatientAppointmentCard> {
  bool _exporting = false;
  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Datos copiados.')));
    }
  }

  Future<void> _calendar() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final saved = await savePatientFile(
        Uint8List.fromList(
          utf8.encode(appointmentCalendar(widget.appointment)),
        ),
        'cita-criph.ics',
        'ics',
      );
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Archivo guardado. Ábrelo con tu calendario para añadir la cita.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar la cita en el calendario.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment,
        date = a.scheduledAt.toLocal(),
        now = DateTime.now();
    final relative = DateUtils.isSameDay(date, now)
        ? 'Hoy · '
        : DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day + 1))
        ? 'Mañana · '
        : '';
    final details =
        '${patientDate(date, includeTime: true)}\n${a.doctorName}\n${a.reason}\nEstado: ${a.statusLabel}\nModalidad: ${a.modality.isEmpty ? 'Por confirmar' : a.modality}\n${a.location}\n${a.preparation}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$relative${patientDate(date, includeTime: true)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(a.reason),
            Text(a.doctorName),
            Text(
              'Estado: ${a.statusLabel}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Modalidad: ${a.modality.isEmpty ? 'Por confirmar' : a.modality}',
            ),
            SelectableText(
              'Lugar: ${a.location.isEmpty ? 'La institución aún no lo ha publicado.' : a.location}',
            ),
            SelectableText(
              'Preparación: ${a.preparation.isEmpty ? 'No hay instrucciones de preparación registradas.' : a.preparation}',
            ),
            if (a.link.startsWith('https://'))
              TextButton.icon(
                onPressed: () => _copy(a.link),
                icon: const Icon(Icons.link),
                label: const Text('Copiar enlace de la consulta'),
              ),
            if (date.isBefore(now) &&
                const ['programada', 'confirmada'].contains(a.status))
              const Text(
                'Fecha pasada. El estado de esta cita está pendiente de actualizar por la institución.',
              ),
            if (date.isAfter(now) &&
                const ['atendida', 'no_asistio'].contains(a.status))
              const Text(
                'El estado registrado corresponde a una cita finalizada, pero la fecha es futura. Confírmalo con recepción.',
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copiar datos de la cita'),
                  onPressed: () => _copy(details),
                ),
                if (a.upcoming)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      _exporting ? 'Guardando…' : 'Añadir a mi calendario',
                    ),
                    onPressed: _exporting ? null : _calendar,
                  ),
              ],
            ),
            if (a.upcoming)
              const Text(
                'El archivo de calendario incluye datos de esta cita y no se actualiza automáticamente si cambia.',
              ),
          ],
        ),
      ),
    );
  }
}
