import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:aprendiendo_flutter/features/admin/data/admin_patient_repository.dart';
import 'package:aprendiendo_flutter/features/admin/presentation/pages/patient_management_page.dart';
import 'package:aprendiendo_flutter/features/medical_record/models/biological_sex.dart';

void main() {
  for (final sex in BiologicalSex.values) {
    test('Registrar y editar ${sex.label} envía ${sex.code} al RPC', () async {
      final sent = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://example.invalid',
        'public-test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          expect(
            request.url.path,
            '/rest/v1/rpc/admin_guardar_paciente_panel1',
          );
          final params = jsonDecode(request.body) as Map<String, dynamic>;
          // Mirror the live pacientes_sexo_biologico_check contract.
          expect(params['p_sexo_biologico'], isIn(['M', 'F', 'X', 'ND']));
          expect(params['p_sexo_biologico'], sex.code);
          expect(params['p_organizacion_id'], 'organization-test');
          sent.add(params);
          return http.Response(
            jsonEncode('patient-test'),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final repository = AdminPatientRepository(client);
      for (final storedId in [null, 'patient-test']) {
        final id = await repository.savePanel1(
          organizationId: 'organization-test',
          patientId: storedId,
          curp: 'XAXX010101HDFABC09',
          name: 'Paciente',
          surnames: 'Prueba',
          birthDate: DateTime(2001, 1, 1),
          biologicalSex: storedId == null ? sex.label : sex.code,
          bloodType: 'O+',
          allergies: const [],
          emergencyName: '',
          emergencyRelationship: '',
          emergencyPhone: '',
        );
        expect(id, 'patient-test');
      }
      expect(sent.first['p_paciente_id'], isNull);
      expect(sent.last['p_paciente_id'], 'patient-test');
      expect(BiologicalSex.fromValue(sex.code), sex);
      expect(BiologicalSex.display(sex.code), sex.label);
    });
  }

  test('Datos opcionales y etiquetas antiguas conservan su significado', () {
    expect(BiologicalSex.toDatabase(null), isNull);
    expect(BiologicalSex.toDatabase('  '), isNull);
    expect(BiologicalSex.toDatabase(' masculino '), 'M');
    expect(BiologicalSex.toDatabase(' nd '), 'ND');
    expect(
      () => BiologicalSex.toDatabase('valor inválido'),
      throwsArgumentError,
    );
    expect(BiologicalSex.display(null), 'Sin dato');
    expect(BiologicalSex.display('Dato anterior'), 'Dato anterior');
  });

  testWidgets(
    'Editar un paciente con código M mantiene Masculino seleccionado',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final saved = <Map<String, dynamic>>[];
      await tester.runAsync(() async {
        await Supabase.initialize(
          url: 'https://example.invalid',
          publishableKey: 'public-test-key',
          authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false,
            detectSessionInUri: false,
            localStorage: EmptyLocalStorage(),
          ),
          httpClient: MockClient((request) async {
            final path = request.url.path;
            Object result;
            if (path == '/rest/v1/pacientes') {
              result = {
                'id': 'patient-test',
                'curp': 'XAXX010101HDFABC09',
                'nombre': 'Paciente',
                'apellidos': 'Prueba',
                'fecha_nacimiento': '2001-01-01',
                'sexo_biologico': 'M',
                'tipo_sangre': 'O+',
              };
            } else if (path == '/rest/v1/rpc/admin_guardar_paciente_con_correo') {
              saved.add(jsonDecode(request.body) as Map<String, dynamic>);
              result = 'patient-test';
            } else {
              expect(
                path,
                isIn([
                  '/rest/v1/contactos_emergencia',
                  '/rest/v1/alergias_pacientes',
                ]),
              );
              result = <Object>[];
            }
            return http.Response(
              jsonEncode(result),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
        );
      });
      addTearDown(() => tester.runAsync(Supabase.instance.dispose));
      await tester.pumpWidget(
        MaterialApp(
          home: PatientPanel1FormPage(
            organizationFuture: Future.value('organization-test'),
            patientId: 'patient-test',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final dropdown = tester.widget<DropdownButtonFormField<BiologicalSex>>(
        find.byType(DropdownButtonFormField<BiologicalSex>),
      );
      expect(dropdown.initialValue, BiologicalSex.male);
      final save = find.text('Guardar cambios');
      await tester.scrollUntilVisible(
        save,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved.single['p_sexo_biologico'], 'M');
      expect(saved.single['p_paciente_id'], 'patient-test');
      expect(tester.takeException(), isNull);
    },
  );
}
