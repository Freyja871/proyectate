import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'package:aprendiendo_flutter/features/patient_activation/presentation/patient_activation_notice.dart';
import 'package:aprendiendo_flutter/features/patient_activation/presentation/patient_activation_page.dart';
import 'support/mobile_access_fakes.dart';

class PendingIdentity extends FakeIdentity {
  bool pending = true;
  @override
  Future<MobileAccount> account() async {
    if (pending) {
      throw const MobileAccessFailure(
        'Cambia tu contraseña.',
        activationRequired: true,
      );
    }
    return super.account();
  }
}

void main() {
  test(
    'El acceso temporal requiere activar antes de abrir el portal o NFC',
    () async {
      final identity = PendingIdentity();
      final nfc = FakeNfcRepository()..value = const NfcCard(linked: false);
      final access = MobileAccessController(identity: identity, nfc: nfc);
      addTearDown(access.dispose);
      addTearDown(identity.events.close);
      await access.initialize();
      expect(access.activationRequired, isTrue);
      expect(access.portalOpen, isFalse);
      expect(nfc.cardCalls, 0);
      expect(
        await access.signIn('patient@example.com', 'temporary-password'),
        isFalse,
      );
      expect(access.activationRequired, isTrue);
      identity.pending = false;
      expect(
        await access.signIn('patient@example.com', 'personal-password'),
        isTrue,
      );
      expect(access.activationRequired, isFalse);
      expect(access.portalOpen, isTrue);
      expect(access.offerCardLink, isTrue);
    },
  );

  testWidgets('El aviso central lleva al formulario de cambio de contraseña', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => PatientActivationNotice(
            onSignOut: () {},
            onChangePassword: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PatientActivationPage(
                  onCompleted: (_) async {},
                  onSignOut: () async {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Cambiar contraseña'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva contraseña'), findsOneWidget);
    expect(find.text('Confirmar contraseña'), findsOneWidget);
    await tester.tap(find.text('Guardar contraseña y continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Usa entre 12 y 128 caracteres.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'La misma pantalla permite cambiar contraseña después de activar',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PatientActivationPage(
            firstAccess: false,
            onCompleted: (_) async {},
            onSignOut: () async {},
          ),
        ),
      );
      expect(find.text('Cambiar contraseña'), findsOneWidget);
      expect(find.text('Guardar nueva contraseña'), findsOneWidget);
      expect(find.text('Ya comprobamos tu acceso temporal.'), findsNothing);
    },
  );
}
