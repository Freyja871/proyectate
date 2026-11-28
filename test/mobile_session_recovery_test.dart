import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/mobile_access/data/mobile_identity_repository.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

import 'support/mobile_access_fakes.dart';

void main() {
  test('La reapertura renueva el token antes de comprobar la cuenta', () async {
    final requests = <String>[];
    final authorization = <String?>[];
    final refreshStarted = Completer<void>();
    final releaseRefresh = Completer<void>();
    const user = {'id': 'test-user', 'email': 'test@example.com'};
    final expired = _token(DateTime.now().subtract(const Duration(hours: 1)));
    final renewed = _token(DateTime.now().add(const Duration(hours: 1)));
    Map<String, Object> session(String accessToken) => {
      'access_token': accessToken,
      'refresh_token': 'test-refresh-token',
      'token_type': 'bearer',
      'user': user,
    };
    final client = SupabaseClient(
      'https://example.invalid',
      'publishable-test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final path = request.url.path;
        requests.add(path);
        if (path == '/auth/v1/token') {
          expect(request.url.queryParameters['grant_type'], 'refresh_token');
          refreshStarted.complete();
          await releaseRefresh.future;
          return _json(session(renewed));
        }
        authorization.add(
          request.headers.entries
              .where((header) => header.key.toLowerCase() == 'authorization')
              .firstOrNull
              ?.value,
        );
        if (path == '/auth/v1/user') return _json(user);
        if (path == '/rest/v1/rpc/portal_activacion_pendiente') {
          return _json(false, request);
        }
        expect(path, '/rest/v1/membresias');
        return _json([
          {'organizacion_id': 'test-org', 'rol': 'paciente', 'activa': true},
        ], request);
      }),
    );
    addTearDown(client.dispose);
    // Reproduce the SDK's initial read from disk before its background refresh.
    // ignore: invalid_use_of_internal_member
    await client.auth.setInitialSession(jsonEncode(session(expired)));
    final nfc = FakeNfcRepository();
    final access = MobileAccessController(
      identity: SupabaseMobileIdentityRepository(client),
      nfc: nfc,
    );
    addTearDown(access.dispose);
    final reopening = access.initialize();
    await refreshStarted.future;
    expect(requests, ['/auth/v1/token']);
    expect(nfc.cardCalls, 0);
    releaseRefresh.complete();
    await reopening;
    expect(requests, [
      '/auth/v1/token',
      '/auth/v1/user',
      '/rest/v1/rpc/portal_activacion_pendiente',
      '/rest/v1/membresias',
    ]);
    expect(authorization, [
      'Bearer $renewed',
      'Bearer $renewed',
      'Bearer $renewed',
    ]);
    expect(access.account?.id, 'test-user', reason: access.message);
    expect(await access.prepareNfcEntry(), NfcScanPurpose.unlock);
    expect(access.portalOpen, isFalse);
  });

  test(
    'Volver del segundo plano permite recuperar la sesión interrumpida',
    () async {
      final identity = _DelayedIdentity();
      final access = MobileAccessController(
        identity: identity,
        nfc: FakeNfcRepository(),
      );
      addTearDown(identity.events.close);
      addTearDown(access.dispose);
      final opening = access.initialize();
      access.lock();
      identity.first.complete(await identity.account());
      await opening;
      expect(access.needsEntryRecovery, isTrue);
      expect(await access.prepareNfcEntry(), NfcScanPurpose.unlock);
      expect(access.portalOpen, isFalse);
    },
  );

  test('Un fallo temporal conserva el acceso NFC para reintentar', () async {
    final identity = FakeIdentity();
    final nfc = FakeNfcRepository()..failCard = true;
    final access = MobileAccessController(identity: identity, nfc: nfc);
    addTearDown(identity.events.close);
    addTearDown(access.dispose);
    expect(await access.prepareNfcEntry(), isNull);
    expect(access.message, 'Sin conexión');
    nfc.failCard = false;
    expect(await access.prepareNfcEntry(), NfcScanPurpose.unlock);
    expect(access.portalOpen, isFalse);
    await access.signOut();
    expect(await access.prepareNfcEntry(), NfcScanPurpose.readBeforeSignIn);
  });
}

class _DelayedIdentity extends FakeIdentity {
  final first = Completer<MobileAccount>();
  int calls = 0;

  @override
  Future<MobileAccount> account() =>
      calls++ == 0 ? first.future : super.account();
}

http.Response _json(Object data, [http.Request? request]) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json'},
  request: request,
);

String _token(DateTime expiry) {
  final payload = base64Url
      .encode(
        utf8.encode(jsonEncode({'exp': expiry.millisecondsSinceEpoch ~/ 1000})),
      )
      .replaceAll('=', '');
  return 'eyJhbGciOiJIUzI1NiJ9.$payload.signature';
}
