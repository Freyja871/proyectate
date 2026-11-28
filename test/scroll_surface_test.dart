import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';
import 'package:aprendiendo_flutter/features/auth/presentation/auth_gate.dart';

void main() {
  for (final list in [false, true]) {
    testWidgets(
      'La rueda funciona en ambos márgenes: ${list ? 'lista' : 'formulario'}',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: list
                  ? FullWidthListView(
                      maxWidth: 420,
                      children: List.generate(
                        20,
                        (i) => SizedBox(height: 70, child: Text('Fila $i')),
                      ),
                    )
                  : const FullWidthScroll(
                      maxWidth: 420,
                      child: SizedBox(height: 1600, child: Text('Contenido')),
                    ),
            ),
          ),
        );
        for (final x in [20.0, 1180.0, 600.0]) {
          final state = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          final previous = state.position.pixels;
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: Offset(x, 250),
              scrollDelta: const Offset(0, 180),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            state.position.pixels,
            greaterThan(previous),
            reason: 'Mouse en x=$x',
          );
        }
      },
    );
  }
  testWidgets('Login real se desplaza con el mouse en el fondo lateral', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 450);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    final state = tester.state<ScrollableState>(find.byType(Scrollable).first);
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(30, 200),
        scrollDelta: Offset(0, 250),
      ),
    );
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(0));
  });
}
