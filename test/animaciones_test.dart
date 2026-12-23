@Tags(['capturas'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/manga_updates.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/pantallas/elegir_tomos.dart';
import 'package:hemeroteca/tema.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo.dart';
import 'dibujos.dart';

/// Tiras de fotogramas para mirar las animaciones con calma. No van al
/// repositorio: `flutter test --tags capturas --update-goldens`
void main() {
  setUpAll(cargarLetras);

  void pantalla(WidgetTester t, [Brightness brillo = Brightness.light]) {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(1080, 2160);
    t.view.devicePixelRatio = 2.625;
    t.platformDispatcher.platformBrightnessTestValue = brillo;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
  }

  /// Una foto en cada uno de los milisegundos de [cuando].
  Future<void> tira(WidgetTester t, String nombre, List<int> cuando) async {
    var ahora = 0;
    for (final ms in cuando) {
      await t.pump(Duration(milliseconds: ms - ahora));
      ahora = ms;
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('tiras/${nombre}_${'$ms'.padLeft(4, '0')}.png'),
      );
    }
    await t.pumpAndSettle();
    debugDisableShadows = true;
  }

  Future<Mundo> conSeries(WidgetTester t) async {
    final m = await Mundo.nuevo();
    for (final (id, titulo, tengo, total) in [
      ('1', 'El faro de tinta', 7, null),
      ('2', 'Última parada: Osaka', 7, 8),
    ]) {
      await m.coleccion.poner(
        Serie(
          id: id,
          titulo: titulo,
          cartel: await dibujarPortada(t, titulo),
          tengo: {for (var i = 1; i <= tengo; i++) i},
          total: total,
        ),
      );
    }
    await t.pumpWidget(m.app);
    await verPortadas(t);
    await t.pumpAndSettle();
    return m;
  }

  testWidgets('comprar', (t) async {
    pantalla(t);
    await conSeries(t);
    await t.tap(find.byTooltip('Ya he comprado el 8').first);
    await t.pump();
    await tira(t, 'comprar', [
      80,
      160,
      230,
      320,
      560,
      660,
      720,
      780,
      860,
      1200,
    ]);
  });

  for (final brillo in Brightness.values) {
    testWidgets('completar ${brillo.name}', (t) async {
      pantalla(t, brillo);
      await conSeries(t);
      await t.tap(find.byTooltip('Ya he comprado el 8').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 790));
      await t.pump();
      await verPortadas(t);
      await tira(t, 'completar_${brillo.name}', [
        100,
        250,
        400,
        500,
        700,
        1200,
        2150,
        2300,
      ]);
    });
  }

  testWidgets('abrir', (t) async {
    pantalla(t);
    await conSeries(t);
    await t.tap(find.text('Manga'));
    await t.pumpAndSettle();
    await verPortadas(t);
    await t.pumpAndSettle();
    await t.tap(find.text('El faro de tinta'));
    await t.pump();
    await tira(t, 'abrir', [60, 120, 180, 240, 300, 600]);
  });

  testWidgets('leer', (t) async {
    pantalla(t);
    await conSeries(t);
    await t.tap(find.text('Leer'));
    await t.pumpAndSettle();
    await verPortadas(t);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('He leído El faro de tinta 1'));
    await t.pump();
    await tira(t, 'leer', [100, 230, 400, 700, 1000]);
  });

  testWidgets('elegir', (t) async {
    pantalla(t);
    final cartel = await dibujarPortada(t, 'El faro de tinta');
    await t.pumpWidget(
      MaterialApp(
        theme: tema(Brightness.light),
        home: ElegirTomos(
          manga: MangaEncontrado(
            titulo: 'El faro de tinta',
            editorial: 'Ejemplo',
            anio: 2021,
            publicados: 18,
            cartel: cartel,
          ),
        ),
      ),
    );
    await verPortadas(t);
    await t.tap(find.text('15'));
    await t.pump();
    await tira(t, 'elegir', [80, 200, 320, 440, 700]);
  });
}
