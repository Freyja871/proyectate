import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/auth/domain/application_access_policy.dart';

void main() {
  AccountMembership membership(
    String role, {
    bool active = true,
    String org = 'org',
  }) => AccountMembership(organizationId: org, role: role, active: active);

  test('Paciente activo entra solo al producto de pacientes', () {
    final rows = [membership('paciente')];
    expect(ApplicationAccessPolicy.patient(rows).role, 'paciente');
    expect(
      () => ApplicationAccessPolicy.staff(rows),
      throwsA(isA<ApplicationAccessDenied>()),
    );
  });
  for (final role in ['admin', 'medico', 'enfermeria']) {
    test('$role entra solo al producto profesional', () {
      final rows = [membership(role)];
      expect(ApplicationAccessPolicy.staff(rows).role, role);
      expect(
        () => ApplicationAccessPolicy.patient(rows),
        throwsA(isA<ApplicationAccessDenied>()),
      );
    });
  }
  test('No se habilitan roles inactivos o desconocidos', () {
    expect(
      () => ApplicationAccessPolicy.staff([membership('admin', active: false)]),
      throwsA(isA<ApplicationAccessDenied>()),
    );
    expect(
      () => ApplicationAccessPolicy.staff([membership('recepcion')]),
      throwsA(isA<ApplicationAccessDenied>()),
    );
    expect(
      () => ApplicationAccessPolicy.patient([]),
      throwsA(isA<ApplicationAccessDenied>()),
    );
  });
  test(
    'Se conserva el bloqueo de portal_es_paciente_en para una cuenta mixta',
    () {
      final rows = [
        membership('paciente', active: false),
        membership('medico'),
      ];
      expect(
        () => ApplicationAccessPolicy.staff(rows),
        throwsA(isA<ApplicationAccessDenied>()),
      );
    },
  );
  test(
    'La membresía de paciente en otra organización no abre permisos cruzados',
    () {
      final rows = [membership('paciente', org: 'otra'), membership('medico')];
      expect(ApplicationAccessPolicy.staff(rows).organizationId, 'org');
      expect(
        () => ApplicationAccessPolicy.patient(rows),
        throwsA(isA<ApplicationAccessDenied>()),
      );
    },
  );
}
