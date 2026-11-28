import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/nfc/application/nfc_scan_controller.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'support/mobile_access_fakes.dart';

void main() {
  Future<void> tick() => Future<void>.delayed(Duration.zero);
  test(
    'Leer para entrar verifica la tarjeta y nunca la vuelve a vincular',
    () async {
      final reader = FakeNfcReader(), repository = FakeNfcRepository();
      final scan = NfcScanController(
        reader: reader,
        repository: repository,
        purpose: NfcScanPurpose.unlock,
      );
      final result = scan.start();
      await tick();
      reader.tag!.complete('11223344');
      await result;
      expect(scan.success, isTrue);
      expect(repository.links, 0);
      scan.dispose();
    },
  );
  test('Tarjeta ajena no abre el acceso', () async {
    final reader = FakeNfcReader(),
        repository = FakeNfcRepository()..matches = false;
    final scan = NfcScanController(
      reader: reader,
      repository: repository,
      purpose: NfcScanPurpose.unlock,
    );
    final result = scan.start();
    await tick();
    reader.tag!.complete('11223344');
    await result;
    expect(scan.success, isFalse);
    expect(scan.message, contains('no corresponde'));
    scan.dispose();
  });
  test(
    'Cancelar durante una verificación descarta su resultado tardío',
    () async {
      final reader = FakeNfcReader(),
          repository = FakeNfcRepository()..verification = Completer<bool>();
      final scan = NfcScanController(
        reader: reader,
        repository: repository,
        purpose: NfcScanPurpose.unlock,
      );
      final result = scan.start();
      await tick();
      reader.tag!.complete('11223344');
      await tick();
      await scan.cancel();
      repository.verification!.complete(true);
      await result;
      expect(scan.success, isFalse);
      scan.dispose();
    },
  );
  test('Vincular es una operación distinta a iniciar', () async {
    final reader = FakeNfcReader(), repository = FakeNfcRepository();
    final scan = NfcScanController(
      reader: reader,
      repository: repository,
      purpose: NfcScanPurpose.link,
    );
    final result = scan.start();
    await tick();
    reader.tag!.complete('11223344');
    await result;
    expect(scan.success, isTrue);
    expect(repository.links, 1);
    scan.dispose();
  });
  test('La PC necesita confirmación de código después de leer', () async {
    final reader = FakeNfcReader(), repository = FakeNfcRepository();
    final scan = NfcScanController(
      reader: reader,
      repository: repository,
      purpose: NfcScanPurpose.approvePc,
      request: PcAccessRequest(
        id: 'test',
        code: 'ABCD1234',
        expiresAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
    );
    final result = scan.start();
    await tick();
    reader.tag!.complete('11223344');
    await result;
    expect(repository.approvals, 0);
    expect(scan.readyToApprove, isTrue);
    await scan.approvePc();
    expect(repository.approvals, 1);
    expect(scan.success, isTrue);
    scan.dispose();
  });
}
