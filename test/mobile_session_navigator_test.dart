import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/mobile_session_navigator.dart';

void main() {
  testWidgets(
    'Bloquear elimina las pantallas clínicas abiertas sobre el portal',
    (tester) async {
      final open = ValueNotifier(true), navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: open,
            builder: (context, value, _) => MobileSessionNavigator(
              navigatorKey: navigator,
              sessionKey: value ? 'patient-test' : null,
              child: Scaffold(
                body: Text(value ? 'Portal protegido' : 'Acceso bloqueado'),
              ),
            ),
          ),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Detalle clínico privado')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detalle clínico privado'), findsOneWidget);
      open.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Detalle clínico privado'), findsNothing);
      expect(find.text('Acceso bloqueado'), findsOneWidget);
      expect(navigator.currentState!.canPop(), isFalse);
      await tester.pumpWidget(const SizedBox());
      open.dispose();
    },
  );
}
