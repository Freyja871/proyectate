import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/medical_record/models/patient_record.dart';
import 'package:aprendiendo_flutter/features/patient_portal/models/patient_portal_data.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_daily_overview.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_appointment_card.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_medical_history_section.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_summary_card.dart';

Widget shell(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('El resumen elige la cita próxima y excluye las canceladas', (
    tester,
  ) async {
    final now = DateTime.now();
    PatientAppointment appointment(String reason, int days, String status) =>
        PatientAppointment(
          id: reason,
          scheduledAt: now.add(Duration(days: days)),
          doctorName: 'Profesional',
          reason: reason,
          status: status,
        );
    int? selected;
    final data = PatientPortalData(
      patient: const PatientRecord(name: 'Paciente', curp: ''),
      contacts: const [],
      appointments: [
        appointment('Lejana', 5, 'confirmada'),
        appointment('Cancelada', 1, 'cancelada'),
        appointment('Más cercana', 2, 'programada'),
      ],
    );
    await tester.pumpWidget(
      shell(
        PatientDailyOverview(
          data: data,
          onOpenPanel: (value) => selected = value,
        ),
      ),
    );
    expect(find.textContaining('Más cercana'), findsOneWidget);
    expect(find.textContaining('Cancelada'), findsNothing);
    await tester.tap(find.text('Ver mis citas'));
    expect(selected, 3);
  });

  testWidgets('La búsqueda encuentra medicamentos y permite quitar el filtro', (
    tester,
  ) async {
    ConsultationRecord consultation(
      String reason,
      List<PrescriptionItem> items,
    ) => ConsultationRecord(
      date: DateTime(2026, 11, 1),
      doctorName: 'Profesional',
      reason: reason,
      diagnosis: '',
      treatment: '',
      consultationNote: '',
      prescriptionItems: items,
    );
    final patient = PatientRecord(
      name: 'Paciente',
      curp: '',
      consultations: [
        consultation('Control', [
          const PrescriptionItem(medication: 'Medicamento de ejemplo'),
        ]),
        consultation('Revisión', []),
      ],
    );
    await tester.pumpWidget(
      shell(PatientMedicalHistorySection(patient: patient)),
    );
    await tester.enterText(find.byType(TextField), 'medicamento de ejemplo');
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 consultas'), findsOneWidget);
    expect(find.textContaining('Revisión'), findsNothing);
    await tester.tap(find.byTooltip('Limpiar búsqueda'));
    await tester.pumpAndSettle();
    expect(find.text('2 de 2 consultas'), findsOneWidget);
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 consultas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Correo largo y letra grande caben en un teléfono', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: const Scaffold(
            body: SingleChildScrollView(
              child: PatientSummaryCard(
                name: 'Paciente de ejemplo',
                email: 'nombre.apellido.largo@correo.example',
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('nombre.apellido.largo@correo.example'), findsOneWidget);
  });

  testWidgets(
    'Copiar cita incluye fecha, médico y estado sin otros datos clínicos',
    (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        shell(
          PatientAppointmentCard(
            appointment: PatientAppointment(
              id: 'cita',
              scheduledAt: DateTime(2026, 11, 10, 9, 30),
              doctorName: 'Profesional de prueba',
              reason: 'Control',
              status: 'confirmada',
            ),
          ),
        ),
      );
      await tester.tap(find.text('Copiar datos de la cita'));
      await tester.pumpAndSettle();
      expect(copied, contains('10/11/2026 a las 09:30'));
      expect(copied, contains('Profesional de prueba'));
      expect(copied, contains('Confirmada'));
    },
  );
}
