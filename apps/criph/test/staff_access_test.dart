import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/staff_access/application/staff_access_controller.dart';
import 'package:aprendiendo_flutter/features/staff_access/data/staff_auth_repository.dart';
import 'package:aprendiendo_flutter/features/staff_access/domain/staff_account.dart';
import 'package:aprendiendo_flutter/features/staff_access/presentation/staff_login_page.dart';

class FakeStaffRepository implements StaffAuthRepository {
  FakeStaffRepository(this.role);
  String role;
  final events = StreamController<void>.broadcast(sync: true);
  int signOuts = 0;
  @override
  Stream<void> get signedOut => events.stream;
  @override
  Future<StaffAccount> signIn(String email, String password) async =>
      StaffAccount(
        userId: 'staff-test',
        email: email,
        organizationId: 'org',
        role: role,
      );
  @override
  Future<void> signOut() async {
    signOuts++;
    events.add(null);
  }
}

void main() {
  for (final role in ['admin', 'medico', 'enfermeria']) {
    test('$role requiere iniciar sesión explícitamente', () async {
      final repo = FakeStaffRepository(role),
          access = StaffAccessController(repo);
      expect(access.account, isNull);
      expect(await access.signIn('staff@example.com', 'test-password'), isTrue);
      expect(access.account!.role, role);
      await access.signOut();
      expect(access.account, isNull);
      access.dispose();
      await repo.events.close();
    });
  }
  test('La aplicación profesional rechaza una cuenta de paciente', () async {
    final repo = FakeStaffRepository('paciente'),
        access = StaffAccessController(repo);
    expect(
      await access.signIn('patient@example.com', 'test-password'),
      isFalse,
    );
    expect(access.account, isNull);
    expect(repo.signOuts, 1);
    expect(access.message, contains('Pacientes'));
    access.dispose();
    await repo.events.close();
  });
  testWidgets(
    'Inicio profesional: logo médico, contraseña y sin NFC ni activación',
    (tester) async {
      final repo = FakeStaffRepository('medico'),
          access = StaffAccessController(repo);
      await tester.pumpWidget(
        MaterialApp(home: StaffLoginPage(access: access)),
      );
      await tester.pumpAndSettle();
      expect(find.text('CRIPH Profesional'), findsOneWidget);
      expect(find.text('Correo del personal'), findsOneWidget);
      expect(find.text('Iniciar con NFC'), findsNothing);
      expect(find.text('Paciente'), findsNothing);
      expect(find.textContaining('Activar equipo'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      access.dispose();
      await repo.events.close();
    },
  );
}
