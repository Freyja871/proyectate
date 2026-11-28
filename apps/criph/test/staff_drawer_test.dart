import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/profile/presentation/widgets/medical_drawer.dart';

void main() {
  for (final nurse in [false, true]) {
    testWidgets('El menú de ${nurse ? "enfermería" : "médico"} no ofrece NFC', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MedicalDrawer(
              email: 'personal@example.com',
              isNurse: nurse,
              onSearchPatient: () {},
              onOpenAppointments: () {},
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.nfc), findsNothing);
      expect(find.text('Acceso con tarjeta NFC'), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });
  }
}
