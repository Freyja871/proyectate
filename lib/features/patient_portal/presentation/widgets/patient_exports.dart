import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:aprendiendo_flutter/core/files/app_file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../models/patient_portal_data.dart';

String _icsEscape(String text) => text
    .replaceAll('\\', '\\\\')
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll('\n', r'\n')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,');
String _stamp(DateTime value) =>
    '${value.toUtc().toIso8601String().split('.').first.replaceAll('-', '').replaceAll(':', '')}Z';

String appointmentCalendar(
  PatientAppointment appointment, {
  DateTime? createdAt,
}) {
  if (!appointment.upcoming) {
    throw StateError('Solo se exportan próximas citas vigentes.');
  }
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//CRIPH//Portal paciente//ES',
    'CALSCALE:GREGORIAN',
    'BEGIN:VEVENT',
    'UID:${_icsEscape(appointment.id)}@criph',
    'DTSTAMP:${_stamp(createdAt ?? DateTime.now())}',
    'DTSTART:${_stamp(appointment.scheduledAt)}',
    'SUMMARY:Cita médica',
    'DESCRIPTION:${_icsEscape('${appointment.doctorName}\n${appointment.reason}\nEstado: ${appointment.statusLabel}\nComprueba los cambios en CRIPH antes de acudir. Esta copia no se actualiza automáticamente.')}',
    if (appointment.location.isNotEmpty)
      'LOCATION:${_icsEscape(appointment.location)}',
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  // RFC 5545 folds content lines at 75 octets, including continuation space.
  final folded = <String>[];
  for (final line in lines) {
    var current = '', bytes = 0;
    for (final rune in line.runes) {
      final char = String.fromCharCode(rune),
          length = utf8.encode(String.fromCharCode(rune)).length;
      if (bytes + length > 75) {
        folded.add(current);
        current = ' ';
        bytes = 1;
      }
      current += char;
      bytes += length;
    }
    folded.add(current);
  }
  return '${folded.join('\r\n')}\r\n';
}

Future<bool> savePatientFile(
  Uint8List bytes,
  String name,
  String extension,
) async {
  return saveAppFile(bytes, name, extension);
}

Future<Uint8List> preparationPdf(List<Map<String, dynamic>> items) async {
  final doc = pw.Document(
    title: 'Preparación de mi consulta',
    author: 'Paciente',
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(
        await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
      ),
      bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 100,
      margin: const pw.EdgeInsets.all(36),
      build: (_) => [
        pw.Text(
          'Preparación de mi consulta',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          'Notas personales seleccionadas por el paciente. No son una receta ni indicaciones médicas.',
        ),
        for (final item in items) ...[
          pw.SizedBox(height: 14),
          pw.Text(
            item['question'] == true ? 'Pregunta' : 'Pendiente',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(item['text'] as String),
          if (item['due'] != null) pw.Text('Fecha personal: ${item['due']}'),
          if (item['appointmentLabel'] != null)
            pw.Text('Cita: ${item['appointmentLabel']}'),
        ],
      ],
    ),
  );
  return doc.save();
}
