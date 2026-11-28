import 'dart:async';
import 'package:aprendiendo_flutter/features/mobile_access/data/mobile_identity_repository.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';
import 'package:aprendiendo_flutter/features/nfc/data/android_nfc_reader.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

class FakeIdentity implements MobileIdentityRepository {
  FakeIdentity({this.role = 'paciente', this.restored = true});
  String role;
  bool restored;
  final events = StreamController<void>.broadcast(sync: true);
  @override
  bool get hasSession => restored;
  @override
  Stream<void> get signedOut => events.stream;
  @override
  Future<MobileAccount> account() async => MobileAccount(
    id: 'test-user',
    email: 'test@example.com',
    organizationId: 'test-org',
    role: role,
    patientOnly: role == 'paciente',
  );
  @override
  Future<void> signIn(String email, String password) async {
    restored = true;
  }

  @override
  Future<void> signOut() async {
    restored = false;
    events.add(null);
  }
}

class FakeNfcRepository implements NfcAccountRepository {
  NfcCard value = const NfcCard(linked: true, lastDigits: '3344');
  bool failCard = false, matches = true;
  int cardCalls = 0, links = 0, approvals = 0, verifications = 0;
  Completer<bool>? verification;
  @override
  Future<NfcCard> card() async {
    cardCalls++;
    if (failCard) throw const NfcFailure('Sin conexión');
    return value;
  }

  @override
  Future<NfcCard> link(String uid) async {
    links++;
    return value = const NfcCard(linked: true, lastDigits: '3344');
  }

  @override
  Future<bool> verify(String uid) async {
    verifications++;
    return verification == null ? matches : verification!.future;
  }

  @override
  Future<PcAccessRequest?> pendingPc() async => null;
  @override
  Future<void> approvePc(String id, String uid) async {
    approvals++;
  }

  @override
  Future<void> rejectPc(String id) async {}
}

class FakeNfcReader implements NfcReader {
  bool available = true;
  Completer<String>? tag;
  @override
  Future<NfcAvailability> status() async =>
      NfcAvailability(available: available, enabled: true);
  @override
  Future<String> readOnce() {
    tag = Completer<String>();
    return tag!.future;
  }

  @override
  Future<void> cancel() async {
    if (tag?.isCompleted == false) tag!.completeError(const NfcReadCancelled());
  }

  @override
  Future<void> openSettings() async {}
}
