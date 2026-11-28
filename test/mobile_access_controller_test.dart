import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'support/mobile_access_fakes.dart';

void main() {
  test('Vincular requiere abrir el portal con contraseña', () async {
    final identity = FakeIdentity();
    final nfc = FakeNfcRepository()..value = const NfcCard(linked: false);
    final access = MobileAccessController(identity: identity, nfc: nfc);
    await access.initialize();
    expect(access.canLinkCard, isFalse);
    expect(access.offerCardLink, isFalse);
    expect(await access.unlockPatient('test-user'), isFalse);
    expect(await access.signIn('test@example.com', 'test-password'), isTrue);
    expect(access.canLinkCard, isTrue);
    expect(access.offerCardLink, isTrue);
    access.dismissCardOffer();
    expect(access.offerCardLink, isFalse);
    expect(access.canLinkCard, isTrue);
    access.lock();
    expect(access.canLinkCard, isFalse);
    access.dispose();
    await identity.events.close();
  });

  test(
    'Con tarjeta confirmada se puede desbloquear y se omite el aviso',
    () async {
      final identity = FakeIdentity();
      final access = MobileAccessController(
        identity: identity,
        nfc: FakeNfcRepository(),
      );
      await access.initialize();
      expect(await access.unlockPatient('test-user'), isTrue);
      expect(access.portalOpen, isTrue);
      expect(access.offerCardLink, isFalse);
      access.lock();
      expect(await access.signIn('test@example.com', 'test-password'), isTrue);
      expect(access.offerCardLink, isFalse);
      access.dispose();
      await identity.events.close();
    },
  );
  test('Una sesión restaurada de paciente espera acceso explícito', () async {
    final identity = FakeIdentity(), nfc = FakeNfcRepository();
    final access = MobileAccessController(identity: identity, nfc: nfc);
    await access.initialize();
    expect(access.account!.patientOnly, isTrue);
    expect(access.card!.linked, isTrue);
    expect(access.portalOpen, isFalse);
    access.dispose();
    await identity.events.close();
  });
  test(
    'La contraseña abre el portal aunque el servicio NFC esté caído',
    () async {
      final identity = FakeIdentity(restored: false),
          nfc = FakeNfcRepository()..failCard = true;
      final access = MobileAccessController(identity: identity, nfc: nfc);
      expect(await access.signIn('test@example.com', 'test-password'), isTrue);
      expect(access.portalOpen, isTrue);
      expect(access.card, isNull);
      expect(access.cardError, isNotNull);
      access.dispose();
      await identity.events.close();
    },
  );
  for (final role in ['medico', 'admin', 'enfermeria']) {
    test('$role no puede abrir CRIPH Pacientes', () async {
      final identity = FakeIdentity(role: role), nfc = FakeNfcRepository();
      final access = MobileAccessController(identity: identity, nfc: nfc);
      await access.initialize();
      expect(access.portalOpen, isFalse);
      expect(access.canUseNfc, isFalse);
      expect(nfc.cardCalls, 0);
      expect(await access.unlockPatient('test-user'), isFalse);
      expect(await access.signIn('test@example.com', 'test-password'), isFalse);
      expect(access.portalOpen, isFalse);
      expect(access.account, isNull);
      expect(access.message, contains('Profesional'));
      access.lock();
      expect(access.portalOpen, isFalse);
      access.dispose();
      await identity.events.close();
    });
  }
  test('Cambiar a un rol de personal impide el desbloqueo por NFC', () async {
    final identity = FakeIdentity(), nfc = FakeNfcRepository();
    final access = MobileAccessController(identity: identity, nfc: nfc);
    await access.initialize();
    identity.role = 'medico';
    expect(await access.unlockPatient('test-user'), isFalse);
    expect(access.portalOpen, isFalse);
    access.dispose();
    await identity.events.close();
  });
}
