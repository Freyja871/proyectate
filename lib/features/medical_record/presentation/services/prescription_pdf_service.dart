import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/patient_record.dart';
import '../../models/biological_sex.dart';

class PrescriptionPdfService {
  const PrescriptionPdfService();

  Future<Uint8List> build({
    required PatientRecord patient,
    required ConsultationRecord consultation,
  }) async {
    final document = pw.Document(
      title: 'Receta médica · ${patient.name}',
      subject: 'Consulta ${consultation.id ?? ''}',
      author: consultation.doctorName,
    );
    final date = consultation.date.toLocal();
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.blue900, width: 1.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'CRIPH',
                style: pw.TextStyle(
                  color: PdfColors.blue900,
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'RECETA MÉDICA',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.SizedBox(height: 18),
          pw.Text(
            'Paciente',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _field('Nombre', patient.name),
          _field('CURP', patient.curp),
          if (patient.age != null) _field('Edad', '${patient.age} años'),
          if (patient.biologicalSex != null)
            _field(
              'Sexo biológico',
              BiologicalSex.display(patient.biologicalSex),
            ),
          if (patient.allergies.isNotEmpty)
            _field('Alergias registradas', patient.allergies.join('; ')),
          pw.SizedBox(height: 14),
          pw.Text(
            'Datos de la consulta',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          _field('Fecha', dateText),
          _field('ID de consulta', consultation.id ?? 'Sin ID'),
          _field('ID de receta', consultation.prescriptionIds.join(', ')),
          _field('Médico', consultation.doctorName),
          _field('Motivo de consulta', consultation.reason),
          _field('Diagnóstico', consultation.diagnosis),
          pw.SizedBox(height: 16),
          pw.Text(
            'Medicamentos e indicaciones',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          ...consultation.prescriptionItems.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${index + 1}. ${item.medication}',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                  if (_has(item.concentration))
                    _field('Concentración', item.concentration!),
                  if (_has(item.dose)) _field('Dosis', item.dose!),
                  if (_has(item.route)) _field('Vía', item.route!),
                  if (_has(item.frequency))
                    _field('Frecuencia', item.frequency!),
                  if (_has(item.duration)) _field('Duración', item.duration!),
                  if (_has(item.instructions))
                    _field('Indicaciones', item.instructions!),
                ],
              ),
            );
          }),
          if (consultation.treatmentPlan.trim().isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'Plan general de tratamiento',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(consultation.treatmentPlan),
          ],
          pw.SizedBox(height: 42),
          pw.Center(
            child: pw.Container(
              width: 240,
              padding: const pw.EdgeInsets.only(top: 8),
              decoration: const pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide(color: PdfColors.black)),
              ),
              child: pw.Column(
                children: [
                  pw.Text(consultation.doctorName),
                  pw.Text('Nombre y firma del médico'),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Uint8List.fromList(await document.save());
  }

  pw.Widget _field(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(
            text: '$label: ',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.TextSpan(text: value),
        ],
      ),
    ),
  );

  bool _has(String? value) => value != null && value.trim().isNotEmpty;
}
