@Tags(['capturas'])
library;

import 'dart:convert';

import 'package:hemeroteca/datos/manga_updates.dart';
import 'package:hemeroteca/pantallas/buscar_manga.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/serie.dart';

import 'apoyo.dart';
import 'dibujos.dart';

/// Genera las imágenes del README con series inventadas:
/// `flutter test --tags capturas --update-goldens`
void main() {
  setUpAll(cargarLetras);

  for (final brillo in Brightness.values) {
    testWidgets('capturas ${brillo.name}', (t) async {
      // Las pruebas cambian las sombras por bordes negros; aquí las queremos.
      debugDisableShadows = false;
      t.view.physicalSize = const Size(1080, 2160);
      t.view.devicePixelRatio = 2.625;
      t.platformDispatcher.platformBrightnessTestValue = brillo;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);

      final m = await Mundo.nuevo();
      final c = m.coleccion;
      Future<String> portada(String titulo) => dibujarPortada(t, titulo);
      Set<int> hasta(int n) => {for (var i = 1; i <= n; i++) i};
      final ene = DateTime(2027, 1, 15);
      await c.poner(
        Serie(
          id: '1',
          titulo: 'El faro de tinta',
          cartel: await portada('El faro de tinta'),
          editorial: 'Ejemplo',
          tengo: hasta(14),
          leidos: hasta(11),
        ),
      );
      await c.poner(
        Serie(
          id: '2',
          titulo: 'Kitsune a medianoche',
          cartel: await portada('Kitsune a medianoche'),
          tengo: hasta(10).difference({7, 9}),
        ),
      );
      await c.poner(
        Serie(
          id: '3',
          titulo: 'Mecánica de tormentas',
          cartel: await portada('Mecánica de tormentas'),
          tengo: hasta(5).difference({3}),
          lanzamientos: [Lanzamiento(tomo: 6, fecha: ene)],
        ),
      );
      await c.poner(
        Serie(
          id: '4',
          titulo: 'Club de té espacial',
          cartel: await portada('Club de té espacial'),
          tengo: hasta(3),
          lanzamientos: [Lanzamiento(tomo: 4, fecha: DateTime(2026, 12, 23))],
        ),
      );
      await c.poner(
        Serie(
          id: '5',
          titulo: 'Última parada: Osaka',
          cartel: await portada('Última parada: Osaka'),
          tengo: hasta(8),
          total: 8,
        ),
      );

      for (final a in [
        Anime(
          id: '1',
          titulo: 'Los cartógrafos del cielo',
          cartel: await portada('Los cartógrafos del cielo'),
          estado: EstadoAnime.viendo,
          vistos: 9,
          episodios: 24,
          anio: 2025,
        ),
        Anime(
          id: '2',
          titulo: 'Ramen a las tres',
          cartel: await portada('Ramen a las tres'),
          estado: EstadoAnime.vista,
          vistos: 12,
          episodios: 12,
          nota: 9,
          anio: 2023,
        ),
        Anime(
          id: '3',
          titulo: 'Bajo la nieve de Sapporo',
          cartel: await portada('Bajo la nieve de Sapporo'),
          tipo: TipoAnime.peli,
          anio: 2024,
        ),
      ]) {
        await c.ponerAnime(
          a.id != '1'
              ? a
              : a.copia(
                  estreno: () =>
                      Estreno(fecha: DateTime(2027, 1, 4), etiqueta: 'T1 E10'),
                ),
        );
      }

      Future<void> foto(String nombre) async {
        await verPortadas(t);
        await t.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../docs/capturas/${nombre}_${brillo.name}.png'),
        );
      }

      await t.pumpWidget(m.app);
      await t.pumpAndSettle();
      await foto('comprar');
      await t.tap(find.text('Manga'));
      await t.pumpAndSettle();
      await foto('manga');
      await t.tap(find.text('Anime'));
      await t.pumpAndSettle();
      await foto('anime');
      await t.tap(find.text('Próximos'));
      await t.pumpAndSettle();
      await foto('proximos');
      await t.tap(find.text('Comprar'));
      await t.pumpAndSettle();
      await t.tap(find.text('El faro de tinta'));
      await t.pumpAndSettle();
      await foto('serie');
      await t.tap(find.byTooltip('Atrás'));
      await t.pumpAndSettle();
      final encontrados = [
        for (final (id, titulo, anio) in [
          (1, 'El faro de tinta', 2021),
          (2, 'El faro de las mareas', 2018),
          (3, 'Farolillos de papel', 2015),
        ])
          {
            'hit_title': titulo,
            'record': {
              'series_id': id,
              'title': titulo,
              'type': 'Manga',
              'year': '$anio',
              'rating_votes': 10 - id,
              'image': {
                'url': {'original': await portada(titulo)},
              },
            },
          },
      ];
      final navegador = t.state<NavigatorState>(find.byType(Navigator));
      navegador
          .push(
            MaterialPageRoute<void>(
              builder: (_) => BuscarManga(
                coleccion: c,
                fuente: MangaUpdates(
                  cliente: MockClient(
                    (_) async => http.Response.bytes(
                      utf8.encode(jsonEncode({'results': encontrados})),
                      200,
                    ),
                  ),
                ),
              ),
            ),
          )
          .ignore();
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'faro');
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      await foto('buscar');
      debugDisableShadows = true;
    });
  }
}
