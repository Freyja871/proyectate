import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aprendiendo_flutter/features/medical_record/models/patient_record.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/widgets/medical_history_panel.dart';

void main() {
  for (final hasPrescription in [false, true]) {
    testWidgets(
      hasPrescription
          ? 'Una receta con medicamentos permite imprimir y descargar'
          : 'Un plan sin receta no muestra acciones de receta',
      (tester) async {
        final consultation = ConsultationRecord(
          id: 'consulta-prueba',
          date: DateTime(2026, 10, 14),
          doctorName: 'Profesional de prueba',
          reason: 'Consulta de prueba',
          diagnosis: 'Diagnóstico de prueba',
          treatment: 'Indicaciones de prueba',
          consultationNote: '',
          prescriptionIds: hasPrescription ? ['receta-prueba'] : [],
          prescriptionItems: hasPrescription
              ? [const PrescriptionItem(medication: 'Medicamento de prueba')]
              : [],
        );
        const patient = PatientRecord(
          name: 'Paciente de prueba',
          curp: 'CURP-DE-PRUEBA',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MedicalHistoryPanel(
                  patient: patient,
                  consultations: [consultation],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.textContaining('Consulta de prueba'));
        await tester.pumpAndSettle();

        expect(find.text('consulta-prueba'), findsOneWidget);
        expect(
          find.text('Imprimir receta'),
          hasPrescription ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Descargar PDF'),
          hasPrescription ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
