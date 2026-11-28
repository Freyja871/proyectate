import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/medical_record/models/patient_record.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/widgets/medical_history_panel.dart';

void main() {
  testWidgets(
    'Las consultas no leen como booleano el desplazamiento del panel',
    (tester) async {
      final bucket = PageStorageBucket();
      final consultations = List.generate(
        8,
        (i) => ConsultationRecord(
          id: 'consulta-$i',
          date: DateTime(2026, 11, 1, i),
          doctorName: 'Médico',
          reason: 'Consulta $i',
          diagnosis: '',
          treatment: '',
          consultationNote: '',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PageStorage(
              bucket: bucket,
              child: KeyedSubtree(
                key: const PageStorageKey('patient-panel-1'),
                child: Builder(
                  builder: (context) {
                    bucket.writeState(context, 120.0);
                    return SingleChildScrollView(
                      child: MedicalHistoryPanel(
                        patient: const PatientRecord(
                          id: 'paciente',
                          name: 'Paciente',
                          curp: '',
                        ),
                        consultations: consultations,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ExpansionTile), findsNWidgets(8));
      await tester.ensureVisible(find.textContaining('Consulta 7'));
      await tester.tap(find.textContaining('Consulta 7'));
      await tester.pumpAndSettle();
      expect(find.text('ID de consulta'), findsOneWidget);
    },
  );
}
