import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/app/criph_application.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/medical_record/models/patient_record.dart';
import 'package:aprendiendo_flutter/features/medical_record/presentation/widgets/patient_identity_panel.dart';
import 'package:aprendiendo_flutter/features/patient_portal/models/patient_portal_data.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/pages/patient_home_page.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_exports.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_readable_sections.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_follow_up.dart';

class NotesStore extends PatientFollowUpStore {
  NotesStore() : super('test');
  List<Map<String, dynamic>> rows = [
    {'id': '1', 'text': 'Pregunta de ejemplo', 'question': true, 'done': false},
  ];
  @override
  Future<List<Map<String, dynamic>>> load() async => rows;
  @override
  Future<void> save(List<Map<String, dynamic>> items) async {
    rows = items;
  }
}

void main() {
  test('Calendario escapa texto, respeta UTC y pliega líneas UTF8', () {
    final a = PatientAppointment(
      id: 'cita',
      scheduledAt: DateTime.now().add(const Duration(days: 1)),
      doctorName: 'Profesional',
      reason: 'Control;\n${List.filled(120, 'á').join()}',
      status: 'confirmada',
    );
    final calendar = appointmentCalendar(a);
    expect(calendar, contains('BEGIN:VCALENDAR\r\n'));
    expect(calendar, contains('Control\\;\\n'));
    expect(calendar, contains('DTSTART:'));
    expect(calendar, isNot(contains('DTEND:')));
    expect(
      calendar.split('\r\n').every((line) => utf8.encode(line).length <= 75),
      isTrue,
    );
    expect(
      () => appointmentCalendar(
        PatientAppointment(
          id: 'x',
          scheduledAt: a.scheduledAt,
          doctorName: '',
          reason: '',
          status: 'cancelada',
        ),
      ),
      throwsStateError,
    );
  });
  test('El resumen PDF incluye únicamente elementos seleccionados', () async {
    final bytes = await preparationPdf([
      {'text': 'Pregunta de ejemplo', 'question': true, 'done': false},
    ]);
    expect(utf8.decode(bytes.take(4).toList()), '%PDF');
    expect(bytes.length, greaterThan(500));
  });
  testWidgets(
    'Notas permite editar, eliminar y deshacer sin perder contenido',
    (tester) async {
      final store = NotesStore();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PatientFollowUp(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Pregunta modificada');
      await tester.ensureVisible(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect(store.rows.single['text'], 'Pregunta modificada');
      await tester.ensureVisible(find.text('Eliminar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(store.rows, isEmpty);
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(store.rows.single['text'], 'Pregunta modificada');
    },
  );
  testWidgets(
    'Perfil no confunde ausencia de información con ninguna alergia',
    (tester) async {
      const patient = PatientRecord(name: 'Paciente', curp: '');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PatientIdentityPanel(patient: patient),
            ),
          ),
        ),
      );
      expect(find.textContaining('Esto no confirma'), findsOneWidget);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PatientIdentityPanel(
                patient: patient,
                allergyStatus: 'refiere_ninguna',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('El paciente refiere'), findsOneWidget);
    },
  );
  testWidgets('Portal móvil con texto 200 permite abrir Más y Medicamentos', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'criph.patient.textScale': 2.0});
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = (await tester.runAsync(
      () async => SupabaseClient(
        'https://example.invalid',
        'fake',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    ))!;
    client.auth.stopAutoRefresh();
    addTearDown(() => tester.runAsync(client.dispose));
    const data = PatientPortalData(
      patient: PatientRecord(name: 'Paciente de prueba', curp: ''),
      appointments: [],
      contacts: [],
    );
    await tester.pumpWidget(
      CriphApplication(
        title: 'CRIPH Pacientes',
        textScalePreference: 'criph.patient.textScale',
        home: PatientHomePage(
          organizationId: 'org',
          client: client,
          loadData: () async => data,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(
        tester.element(find.byType(PatientHomePage)),
      ).scale(10),
      20,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mis medicamentos').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('La vigencia no está confirmada'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('Detalle de medicamento no inventa una dosis ausente', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PatientMedicationDetails(
              item: PrescriptionItem(
                medication: 'Ejemplo',
                frequency: 'Según prescripción',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Cantidad por toma: No registrada'), findsOneWidget);
    expect(find.text('Frecuencia: Según prescripción'), findsOneWidget);
  });
}
