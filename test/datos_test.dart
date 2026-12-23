import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/catalogo.dart';
import 'package:hemeroteca/datos/libros.dart';
import 'package:hemeroteca/datos/programador_avisos.dart';
import 'package:hemeroteca/datos/red.dart';
import 'package:hemeroteca/datos/tmdb.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo.dart';

class _Recursos extends CachingAssetBundle {
  _Recursos(this.texto);
  final String texto;
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(texto));
}

String _catalogo(String fecha, {int publicados = 1}) => jsonEncode({
  'version': 1,
  'actualizado': fecha,
  'series': [
    {'titulo': 'Prueba', 'editorial': 'Una', 'publicados': publicados},
  ],
});

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200);

void main() {
  group('guardar y restaurar', () {
    test('todo vuelve igual', () async {
      final m = await Mundo.nuevo();
      final c = m.coleccion;
      await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1, 2}));
      await c.ponerAnime(
        Anime(
          id: '2',
          titulo: 'Peli',
          tipo: TipoAnime.peli,
          nota: 9,
          estreno: Estreno(fecha: DateTime(2027, 2, 1), etiqueta: 'Estreno'),
        ),
      );
      final copia = c.exportar();
      expect(Mundo(m.prefs).coleccion.exportar(), copia);
      await c.quitar('1');
      await c.quitarAnime('2');
      expect(c.revisarCopia(copia), (1, 1));
      await c.importar(copia);
      expect(c.exportar(), copia);
    });

    test('una copia mala avisa en español y no toca nada', () async {
      final c = (await Mundo.nuevo()).coleccion;
      await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
      final antes = c.exportar();
      for (final mala in [
        'hola',
        '{}',
        '{"version":99,"series":[]}',
        '{"version":1,"series":[{}]}',
        '{"version":1,"series":[{"id":"1","titulo":"X"},{"id":"1","titulo":"Y"}]}',
        '{"version":1,"series":[{"id":"1","titulo":"X","tengo":[100000000]}]}',
        '{"version":1,"series":[{"id":"1","titulo":"X","isbns":{"9":"3"}}]}',
      ]) {
        expect(() => c.importar(mala), throwsFormatException, reason: mala);
        expect(c.exportar(), antes, reason: mala);
      }
    });

    test('juntar una copia no borra nada', () async {
      final c = (await Mundo.nuevo()).coleccion;
      await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
      await c.ponerAnime(const Anime(id: '1', titulo: 'Peli'));
      await c.juntar(
        '{"version":1,"series":[{"id":"x","titulo":"prueba","tengo":[2]},'
        '{"id":"y","titulo":"Otra","tengo":[0]}]}',
      );
      expect(c.series, hasLength(2));
      expect(c.porId('x')!.tengo, {1, 2});
      expect(c.animes, hasLength(1));
    });

    test('unos datos ilegibles no se pierden al guardar encima', () async {
      final m = await Mundo.nuevo(guardado: {'coleccion': 'roto'});
      expect(m.coleccion.datosIlegibles, 'roto');
      await m.coleccion.poner(const Serie(id: '1', titulo: 'X'));
      final otra = Mundo(m.prefs).coleccion;
      expect(otra.datosIlegibles, 'roto');
      expect(otra.series, hasLength(1));
      await otra.descartarIlegibles();
      expect(Mundo(m.prefs).coleccion.datosIlegibles, isNull);
    });

    test('tocar una serie ya borrada no falla', () async {
      final c = (await Mundo.nuevo()).coleccion;
      await c.marcar('nada', 1, tengo: true);
      expect(c.series, isEmpty);
    });
  });

  group('catálogo', () {
    test('sin red manda el último descargado, no el de la app', () async {
      SharedPreferences.setMockInitialValues({
        'catalogo': _catalogo('2026-12-20', publicados: 15),
      });
      final prefs = await SharedPreferences.getInstance();
      final c = await Catalogo.local(
        prefs,
        recursos: _Recursos(_catalogo('2026-12-01', publicados: 14)),
      );
      expect(c.fichas.single.publicados, 15);
      final sinRed = MockClient((_) async => throw http.ClientException('no'));
      expect(await Catalogo.descargar(prefs, c, cliente: sinRed), isNull);
    });

    test('una app recién actualizada gana a una descarga vieja', () async {
      SharedPreferences.setMockInitialValues({
        'catalogo': _catalogo('2026-11-01'),
      });
      final c = await Catalogo.local(
        await SharedPreferences.getInstance(),
        recursos: _Recursos(_catalogo('2026-12-01', publicados: 14)),
      );
      expect(c.fichas.single.publicados, 14);
    });

    test('se descarta una descarga rota o más vieja', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final actual = Catalogo.desdeTexto(_catalogo('2026-12-10'));
      for (final (texto, vale) in [
        ('<html>', false),
        (_catalogo('2026-12-01'), false),
        (_catalogo('2026-12-11'), true),
      ]) {
        final cliente = MockClient((_) async => http.Response(texto, 200));
        final r = await Catalogo.descargar(prefs, actual, cliente: cliente);
        expect(r != null, vale, reason: texto);
      }
    });

    test('una serie recién añadida recibe sus datos al momento', () async {
      final c = (await Mundo.nuevo()).coleccion;
      await c.usarCatalogo(
        Catalogo.desdeTexto(_catalogo('2026-12-01', publicados: 7)),
      );
      await c.poner(const Serie(id: '1', titulo: 'prueba'));
      expect(c.porId('1')!.publicados, 7);
    });
  });

  group('avisos', () {
    test('uno por salida, a las diez, y ninguno si están apagados', () async {
      final m = await Mundo.nuevo();
      await m.coleccion.poner(
        Serie(
          id: '1',
          titulo: 'Prueba',
          tengo: const {1},
          lanzamientos: [
            Lanzamiento(tomo: 1, fecha: DateTime(2027, 1, 1), manual: true),
            Lanzamiento(tomo: 2, fecha: DateTime(2027, 1, 15), manual: true),
          ],
        ),
      );
      final p = ProgramadorAvisos(m.coleccion, m.ajustes, m.avisador);
      addTearDown(p.dispose);
      await p.programar();
      expect(m.avisador.programados.single, isEmpty);

      await m.ajustes.ponerAvisos(true);
      await p.programar();
      await p.programar(); // Nada nuevo: no se repite.
      expect(m.avisador.programados, hasLength(2));
      final a = m.avisador.programados.last.single;
      expect(a.cuando, DateTime(2027, 1, 15, 10));
      expect(a.texto, 'Tomo 2: sale hoy');
    });
  });

  group('TMDB', () {
    test('busca solo anime y manda la clave corta', () async {
      late Uri pedida;
      final tmdb = Tmdb(
        'a' * 32,
        cliente: MockClient((r) async {
          pedida = r.url;
          Map<String, Object?> fila(
            int id,
            String tipo,
            String idioma,
            int g,
          ) => {
            'id': id,
            'media_type': tipo,
            'original_language': idioma,
            'genre_ids': [g],
            'name': 'Serie $id',
            'title': 'Peli $id',
            'first_air_date': '2020-04-01',
            'release_date': '',
            'poster_path': null,
          };
          return _json({
            'results': [
              fila(1, 'tv', 'ja', 16),
              fila(2, 'movie', 'ja', 16),
              fila(3, 'tv', 'en', 16),
              fila(4, 'movie', 'ja', 18),
              {'id': 5, 'media_type': 'person', 'name': 'Alguien'},
            ],
          });
        }),
      );
      final r = await tmdb.buscar('algo');
      expect(r.map((a) => a.titulo), ['Serie 1', 'Peli 2']);
      expect(r.first.anio, 2020);
      expect(r.last.anio, isNull);
      expect(pedida.queryParameters['api_key'], 'a' * 32);
    });

    test('explica una clave mala', () {
      final tmdb = Tmdb(
        'token',
        cliente: MockClient((_) async => http.Response('', 401)),
      );
      expect(
        tmdb.buscar('algo'),
        throwsA(
          isA<ErrorBusqueda>().having((e) => e.mensaje, '', contains('clave')),
        ),
      );
    });

    test('refresca una vez al día sin tocar lo del usuario', () async {
      var peticiones = 0;
      final tmdb = Tmdb(
        'token',
        cliente: MockClient((_) async {
          peticiones++;
          return _json({
            'number_of_episodes': 24,
            'next_episode_to_air': {
              'air_date': '2027-01-10',
              'season_number': 2,
              'episode_number': 1,
            },
          });
        }),
      );
      final c = (await Mundo.nuevo()).coleccion;
      await c.ponerAnime(
        const Anime(
          id: '1',
          titulo: 'Mi título',
          tmdbId: 9,
          vistos: 12,
          nota: 8,
          episodios: 12,
          estado: EstadoAnime.vista,
        ),
      );
      await c.actualizarAnimes((_) => tmdb);
      await c.actualizarAnimes((_) => tmdb);
      expect(peticiones, 1);
      final a = c.animes.single;
      expect(
        (a.titulo, a.vistos, a.nota, a.episodios),
        ('Mi título', 12, 8, 24),
      );
      expect(c.proximas.single.detalle, 'T2 E1');
    });
  });

  test('una ficha rota de TMDB no frena a las demás', () async {
    final tmdb = Tmdb(
      'token',
      cliente: MockClient(
        (r) async => r.url.path.endsWith('/1')
            ? http.Response('', 404)
            : _json({'number_of_episodes': 24}),
      ),
    );
    final c = (await Mundo.nuevo()).coleccion;
    await c.ponerAnime(const Anime(id: '1', titulo: 'A', tmdbId: 1));
    await c.ponerAnime(const Anime(id: '2', titulo: 'B', tmdbId: 2));
    await c.actualizarAnimes((_) => tmdb);
    expect(c.animePorId('2')!.episodios, 24);
  });

  test('entiende los títulos de los libros', () {
    const series = [
      Serie(id: '1', titulo: 'Blue Lock'),
      Serie(id: '2', titulo: 'Blue Lock Episode Nagi'),
      Serie(id: '3', titulo: 'Eyeshield 21'),
    ];
    for (final (titulo, id, tomo) in [
      ('Blue Lock nº 32', '1', 32),
      ('Blue Lock Episode Nagi nº 06', '2', 6),
      ('Eyeshield 21 nº 11/13', '3', 11),
      ('Eyeshield 21', '3', null),
      ('Otra cosa', null, null),
    ]) {
      final p = interpretar(titulo, series);
      expect((p.serie?.id, p.tomo), (id, tomo), reason: titulo);
    }
  });
}
