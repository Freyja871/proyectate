import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aprendiendo_flutter/features/medical_record/models/patient_record.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/services/prescription_pdf_service.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/widgets/prescription_actions.dart';

const _patient = PatientRecord(
  name: 'Paciente de prueba',
  curp: 'CURP-DE-PRUEBA',
);

ConsultationRecord _consultation({int itemCount = 1}) => ConsultationRecord(
  id: 'consulta-prueba',
  date: DateTime(2026, 10, 14),
  doctorName: 'Profesional de prueba',
  reason: 'Consulta de prueba',
  diagnosis: 'Diagnóstico de prueba',
  treatment: 'Indicaciones de prueba',
  treatmentPlan: 'Plan general de prueba',
  consultationNote: '',
  prescriptionIds: const ['receta-prueba'],
  prescriptionItems: List.generate(
    itemCount,
    (index) => PrescriptionItem(
      medication: 'Medicamento de prueba ${index + 1}',
      dose: 'Dosis de prueba',
      instructions: 'Indicaciones de prueba para verificar el documento.',
    ),
  ),
);

void main() {
  test('Genera un PDF desde el proceso de trabajo', () async {
    final bytes = await const PrescriptionPdfService().build(
      patient: _patient,
      consultation: _consultation(),
    );
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(latin1.decode(bytes), contains('%%EOF'));
  });

  test('Genera varias páginas con muchos medicamentos', () async {
    final bytes = await const PrescriptionPdfService().build(
      patient: _patient,
      consultation: _consultation(itemCount: 24),
    );
    final pages = RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes));
    expect(pages.length, greaterThan(1));
  });

  testWidgets('Bloquea clics repetidos y vuelve a habilitar tras un error', (
    tester,
  ) async {
    final service = _WaitingPdfService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrescriptionActions(
            patient: _patient,
            consultation: _consultation(),
            pdfService: service,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Imprimir receta'));
    await tester.pump();
    expect(find.text('Generando PDF…'), findsOneWidget);
    final buttons = find.byWidgetPredicate((widget) => widget is OutlinedButton);
    expect(buttons, findsNWidgets(2));
    for (final button in tester.widgetList<OutlinedButton>(
      buttons,
    )) {
      expect(button.onPressed, isNull);
    }
    expect(service.calls, 1);

    service.result.completeError(StateError('Error de prueba'));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    for (final button in tester.widgetList<OutlinedButton>(
      buttons,
    )) {
      expect(button.onPressed, isNotNull);
    }
    expect(find.textContaining('Error de prueba'), findsOneWidget);
  });
}

class _WaitingPdfService extends PrescriptionPdfService {
  final result = Completer<Uint8List>();
  int calls = 0;

  @override
  Future<Uint8List> build({
    required PatientRecord patient,
    required ConsultationRecord consultation,
  }) {
    calls++;
    return result.future;
  }
}
