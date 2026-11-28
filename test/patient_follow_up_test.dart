import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprendiendo_flutter/features/patient_portal/presentation/widgets/patient_follow_up.dart';

class MemoryStore extends PatientFollowUpStore {
  MemoryStore() : super('test');
  List<Map<String, dynamic>> items = [];
  bool fail = false;
  @override
  Future<List<Map<String, dynamic>>> load() async => items;
  @override
  Future<void> save(List<Map<String, dynamic>> next) async {
    if (fail) throw StateError('test failure');
    items = next;
  }
}

void main() {
  testWidgets(
    'Una pregunta se conserva al volver al seguimiento y puede completarse',
    (tester) async {
      final store = MemoryStore();
      Widget page() => MaterialApp(
        home: Scaffold(body: PatientFollowUp(store: store)),
      );
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pregunta para consulta'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Llevar resultados');
      await tester.ensureVisible(find.text('Guardar en mi seguimiento'));
      await tester.tap(find.text('Guardar en mi seguimiento'));
      await tester.pumpAndSettle();
      expect(store.items.single['question'], true);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(find.text('Llevar resultados'), findsOneWidget);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      expect(store.items.single['done'], true);
    },
  );

  testWidgets('Si falla el guardado conserva el texto y los datos previos', (
    tester,
  ) async {
    final store = MemoryStore()..fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PatientFollowUp(store: store)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mi pendiente');
    await tester.ensureVisible(find.text('Guardar en mi seguimiento'));
    await tester.tap(find.text('Guardar en mi seguimiento'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Mi pendiente',
    );
    expect(find.textContaining('No se pudo guardar.'), findsOneWidget);
  });
}
