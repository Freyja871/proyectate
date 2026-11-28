import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/mobile_login_page.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/nfc_link_invitation.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'package:aprendiendo_flutter/features/nfc/presentation/nfc_scan_page.dart';
import 'support/mobile_access_fakes.dart';

void main() {
  const manual = 'Iniciar sesión con correo y contraseña';

  testWidgets('La primera apertura inicia el lector y ofrece acceso manual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final identity = FakeIdentity(restored: false);
    final nfc = FakeNfcRepository();
    final reader = FakeNfcReader();
    final access = MobileAccessController(identity: identity, nfc: nfc);
    addTearDown(access.dispose);
    addTearDown(identity.events.close);
    var passwordVisible = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            void showPassword(bool value) =>
                setState(() => passwordVisible = value);
            return MobileLoginPage(
              access: access,
              onNfc: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NfcScanPage(
                    reader: reader,
                    repository: nfc,
                    purpose: access.entryPurpose,
                    onUsePassword: () => showPassword(true),
                  ),
                ),
              ),
              showPassword: passwordVisible,
              onShowPassword: showPassword,
            );
          },
        ),
      ),
    );
    final nfcButton = find.text('Iniciar con NFC');
    expect(
      tester.getCenter(nfcButton).dy,
      lessThan(tester.getCenter(find.text(manual)).dy),
    );
    expect(find.byType(TextField), findsNothing);
    await tester.tap(nfcButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(reader.tag, isNotNull);
    expect(find.text('Esperando tu tarjeta…'), findsOneWidget);
    reader.tag!.complete('11223344');
    await tester.pumpAndSettle();
    expect(find.textContaining('Tarjeta leída'), findsOneWidget);
    expect(nfc.links, 0);
    expect(nfc.verifications, 0);
    expect(access.portalOpen, isFalse);
    await tester.tap(find.text(manual));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(nfcButton, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El botón sigue visible al comprobar la vinculación', (
    tester,
  ) async {
    final identity = FakeIdentity();
    final nfc = FakeNfcRepository()..value = const NfcCard(linked: false);
    final access = MobileAccessController(identity: identity, nfc: nfc);
    addTearDown(access.dispose);
    addTearDown(identity.events.close);
    await access.initialize();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: access,
          builder: (context, _) => MobileLoginPage(
            access: access,
            onNfc: () {},
            showPassword: false,
            onShowPassword: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Vincular NFC'), findsOneWidget);
    expect(access.entryPurpose, NfcScanPurpose.readBeforeSignIn);
    nfc.value = const NfcCard(linked: true);
    await access.refreshCard();
    await tester.pump();
    expect(find.text('Iniciar con NFC'), findsOneWidget);
    expect(access.entryPurpose, NfcScanPurpose.unlock);
    nfc.failCard = true;
    await access.refreshCard();
    await tester.pump();
    expect(find.text('Iniciar con NFC'), findsOneWidget);
    expect(find.text('Vincular NFC'), findsNothing);
    expect(access.entryPurpose, NfcScanPurpose.readBeforeSignIn);
    expect(tester.takeException(), isNull);
  });

  testWidgets('La invitación animada permite vincular o continuar', (
    tester,
  ) async {
    var linkCalls = 0;
    var dismissCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NfcLinkInvitation(
            onLink: () => linkCalls++,
            onDismiss: () => dismissCalls++,
          ),
        ),
      ),
    );
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vincular NFC'));
    await tester.tap(find.text('Ahora no'));
    expect(linkCalls, 1);
    expect(dismissCalls, 1);
  });
}
