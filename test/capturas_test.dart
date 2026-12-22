@Tags(['capturas'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/painting.dart' show debugDisableShadows;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/main.dart';
import 'package:hemeroteca/modelo/serie.dart';

import 'widget_test.dart' show nueva;

/// Genera las imágenes del README con series inventadas:
/// `flutter test --tags capturas --update-goldens`
Future<void> _fuente(String familia, List<String> archivos) async {
  final raiz = Platform.environment['FLUTTER_ROOT']!;
  final cargador = FontLoader(familia);
  for (final a in archivos) {
    final bytes = File(
      '$raiz/bin/cache/artifacts/material_fonts/$a',
    ).readAsBytesSync();
    cargador.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await cargador.load();
}

void main() {
  setUpAll(() async {
    await _fuente('Roboto', [
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Black.ttf',
    ]);
    await _fuente('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  for (final brillo in Brightness.values) {
    testWidgets('capturas ${brillo.name}', (t) async {
      // Las pruebas cambian las sombras por bordes negros; aquí las queremos.
      debugDisableShadows = false;
      t.view.physicalSize = const Size(1080, 2160);
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.platformBrightnessTestValue = brillo;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);

      final c = await nueva();
      Set<int> hasta(int n) => {for (var i = 1; i <= n; i++) i};
      final ene = DateTime(2027, 1, 15);
      await c.poner(
        Serie(id: '1', titulo: 'El faro de tinta', editorial: 'Ejemplo', tengo: hasta(14), leidos: hasta(11)),
      );
      await c.poner(
        Serie(id: '2', titulo: 'Kitsune a medianoche', tengo: hasta(10).difference({7, 9})),
      );
      await c.poner(
        Serie(
          id: '3',
          titulo: 'Mecánica de tormentas',
          tengo: hasta(5).difference({3}),
          lanzamientos: [Lanzamiento(tomo: 6, fecha: ene)],
        ),
      );
      await c.poner(
        Serie(
          id: '4',
          titulo: 'Club de té espacial',
          tengo: hasta(3),
          lanzamientos: [Lanzamiento(tomo: 4, fecha: DateTime(2026, 12, 23))],
        ),
      );
      await c.poner(
        Serie(id: '5', titulo: 'Última parada: Osaka', tengo: hasta(8), total: 8),
      );

      Future<void> foto(String nombre) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../docs/capturas/${nombre}_${brillo.name}.png'),
      );

      await t.pumpWidget(HemerotecaApp(coleccion: c));
      await t.pumpAndSettle();
      await foto('comprar');
      await t.tap(find.text('Colección'));
      await t.pumpAndSettle();
      await foto('coleccion');
      await t.tap(find.text('Próximos'));
      await t.pumpAndSettle();
      await foto('proximos');
      await t.tap(find.text('Comprar'));
      await t.pumpAndSettle();
      await t.tap(find.text('El faro de tinta'));
      await t.pumpAndSettle();
      await foto('serie');
      debugDisableShadows = true;
    });
  }
}
