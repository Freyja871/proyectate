import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aprendiendo_flutter/app/criph_application.dart';
import 'package:aprendiendo_flutter/core/theme/criph_theme.dart';

void main() {
  testWidgets('La pestaña abre el icono al lado y guarda los ajustes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = CriphApplication(
      title: 'CRIPH',
      textScalePreference: 'criph.test.textScale',
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Pantalla'),
          actions: [
            IconButton(
              tooltip: 'Otra acción',
              icon: const Icon(Icons.refresh),
              onPressed: () {},
            ),
          ],
        ),
        body: const Center(child: Text('Contenido')),
      ),
    );
    const openMenu = 'Abrir menú de ajustes';
    final content = find.text('Contenido');
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    final tab = tester.getRect(find.byTooltip(openMenu));
    expect(tab.size, const Size.square(48));
    expect(
      tab.top,
      greaterThan(tester.getBottomRight(find.byTooltip('Otra acción')).dy),
    );
    expect(find.byTooltip('Accesibilidad'), findsNothing);

    await tester.tap(find.byTooltip(openMenu));
    await tester.pumpAndSettle();
    final accessibility = find.byTooltip('Accesibilidad');
    expect(tester.getCenter(accessibility).dx, lessThan(tab.left));
    expect(find.text('Tamaño del texto'), findsNothing);
    await tester.tap(accessibility);
    await tester.pumpAndSettle();

    await tester.tap(find.text('150 %'));
    await tester.pumpAndSettle();
    expect(MediaQuery.textScalerOf(tester.element(content)).scale(10), 15);
    await tester.tap(find.text('Alto contraste'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(content)).colorScheme,
      CriphTheme.highContrast.colorScheme,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Tamaño del texto'), findsNothing);
    await tester.tap(find.byTooltip(openMenu));
    await tester.pumpAndSettle();
    await tester.tap(content);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Accesibilidad'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(MediaQuery.textScalerOf(tester.element(content)).scale(10), 15);
    expect(
      Theme.of(tester.element(content)).colorScheme,
      CriphTheme.highContrast.colorScheme,
    );
    expect(tester.takeException(), isNull);
  });
}
