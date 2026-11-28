import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/auth/data/nfc_connection_input.dart';
import 'package:aprendiendo_flutter/features/auth/presentation/auth_gate.dart';

void main() {
  test('accepts the local port and addresses users copy from the bridge', () {
    for (final input in [
      '8765',
      ' 8765 ',
      '127.0.0.1:8765',
      'http://127.0.0.1:8765/',
      'http://localhost:8765',
    ]) {
      expect(parseNfcBridgePort(input), 8765, reason: input);
    }
  });

  test('rejects remote endpoints, embedded credentials and invalid ports', () {
    for (final input in [
      '',
      '0',
      '80',
      '65536',
      '192.168.1.10:8765',
      'https://localhost:8765',
      'http://user:password@localhost:8765',
      'localhost:8765/api',
      'localhost:8765?key=value',
    ]) {
      expect(parseNfcBridgePort(input), isNull, reason: input);
    }
  });

  testWidgets(
    'El personal no tiene botones NFC y conserva el acceso con contraseña',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar con NFC'), findsNothing);
      expect(find.text('Configurar NFC'), findsNothing);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      await tester.tap(find.text('Paciente'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar con NFC'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('password login precedes NFC login and NFC settings are last', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.resetPhysicalSize();
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    final password = find.text('Iniciar sesión');
    final nfc = find.text('Iniciar con NFC');
    final settings = find.text('Configurar NFC');
    expect(password, findsOneWidget);
    expect(nfc, findsOneWidget);
    expect(settings, findsOneWidget);
    expect(tester.getTopLeft(password).dy, lessThan(tester.getTopLeft(nfc).dy));
    expect(tester.getTopLeft(nfc).dy, lessThan(tester.getTopLeft(settings).dy));
    final nfcButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Iniciar con NFC'),
    );
    expect(nfcButton.onPressed, isNotNull);
    final passwordButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Iniciar sesión'),
    );
    expect(passwordButton.onPressed, isNotNull);
    expect(find.textContaining('sin vincular una tarjeta'), findsOneWidget);
    expect(password, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
