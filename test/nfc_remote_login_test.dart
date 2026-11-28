import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/auth/presentation/nfc_remote_login_page.dart';

class RemoteApi extends NfcRemoteApi {
  int created = 0, cancelled = 0;
  bool phone = false;
  String status = 'pendiente';
  @override
  Future<Map<String, dynamic>> call(
    String action,
    Map<String, dynamic> payload,
  ) async {
    if (action == 'create') {
      created++;
      return {'id': 'request-$created', 'codigo': 'CODE000$created'};
    }
    if (action == 'cancel') {
      cancelled++;
      return {};
    }
    if (action == 'status') return {'estado': status, 'celular_abierto': phone};
    throw StateError('No debe canjear una solicitud sin aprobar');
  }
}

void main() {
  Future<void> open(WidgetTester tester, RemoteApi api) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<bool>(
                  builder: (_) =>
                      NfcRemoteLoginPage(email: 'test@example.com', api: api),
                ),
              ),
              child: const Text('Abrir NFC'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir NFC'));
    await tester.pumpAndSettle();
  }

  testWidgets('PC espera celular y reintenta con otra solicitud', (
    tester,
  ) async {
    final api = RemoteApi();
    await open(tester, api);
    expect(find.text('CODE0001'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining('Esperando al celular'), findsOneWidget);
    api.phone = true;
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining('Celular conectado'), findsOneWidget);
    await tester.ensureVisible(find.text('Volver a intentar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver a intentar'));
    await tester.pumpAndSettle();
    expect(api.created, 2);
    expect(api.cancelled, 1);
    expect(find.text('CODE0002'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Cancelar abandona la pantalla y cancela la solicitud', (
    tester,
  ) async {
    final api = RemoteApi();
    await open(tester, api);
    await tester.ensureVisible(find.text('Cancelar proceso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar proceso'));
    await tester.pumpAndSettle();
    expect(api.cancelled, 1);
    expect(find.text('Abrir NFC'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
