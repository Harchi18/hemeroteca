import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/caratulas.dart';
import 'package:hemeroteca/datos/catalogo.dart';
import 'package:hemeroteca/datos/imagen_guardada.dart';
import 'package:hemeroteca/datos/kitsu.dart';
import 'package:hemeroteca/datos/manga_updates.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/parecido.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/pantallas/buscar_anime.dart';
import 'package:hemeroteca/pantallas/buscar_manga.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo.dart';

http.Response _json(Object o) => http.Response.bytes(
  utf8.encode(jsonEncode(o)),
  200,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> _manga(
  int id,
  String titulo, {
  String? encontrado,
  int votos = 0,
  String tipo = 'Manga',
  bool imagen = true,
}) => {
  'hit_title': encontrado ?? titulo,
  'record': {
    'series_id': id,
    'title': titulo,
    'type': tipo,
    'year': '2019',
    'rating_votes': votos,
    'image': {
      'url': {
        'original': imagen
            ? 'https://cdn.mangaupdates.com/image/i$id.jpg'
            : null,
      },
    },
  },
};

MangaUpdates _mangas(List<Map<String, Object?>> Function(String) resultados) =>
    MangaUpdates(
      cliente: MockClient((r) async {
        expect(r.headers['User-Agent'], contains('Hemeroteca'));
        if (r.method == 'GET') return _json({}); // Wikidata no sabe nada.
        final buscado = (jsonDecode(r.body) as Map)['search'] as String;
        return _json({'results': resultados(buscado)});
      }),
    );

Map<String, Object?> _anime(
  String id,
  String titulo, {
  Map<String, String> titulos = const {},
  String tipo = 'TV',
  int fama = 0,
  int? episodios = 12,
  String? siguiente,
}) => {
  'id': id,
  'attributes': {
    'canonicalTitle': titulo,
    'titles': titulos,
    'subtype': tipo,
    'userCount': fama,
    'episodeCount': episodios,
    'startDate': '2020-04-01',
    'nextRelease': siguiente,
    'posterImage': null,
  },
};

void main() {
  test('compara títulos en cualquier idioma', () {
    expect(parecido('kimetsu', 'Kimetsu no Yaiba'), 1);
    expect(parecido('千と千尋', '千と千尋の神隠し'), 1);
    expect(parecido('千と千尋の神隠し', '君の名は。'), 3);
    expect(parecido('Bokutachi', 'Bōkutachi'), 0);
    expect(parecido('shingeki kyojin', 'Shingeki no Kyojin'), 2);
  });

  test('quita las coletillas de las ediciones españolas', () {
    expect(variantes('Maximum Berserk'), ['Maximum Berserk', 'Berserk']);
    expect(variantes('Ajin: Semihumano').last, 'Ajin');
    expect(
      variantes('Akame Ga Kill! Edición Coleccionista').last,
      'Akame Ga Kill!',
    );
    expect(variantes('Monster'), ['Monster']);
  });

  test('ordena por parecido y fama, y enseña el título buscado', () async {
    final r = await _mangas(
      (_) => [
        _manga(1, 'Shingeki Anthology', encontrado: 'Ataque a los titanes: X'),
        _manga(2, 'Ataque a los titanes', votos: 3),
        _manga(
          3,
          'Shingeki no Kyojin',
          encontrado: 'Ataque a los titanes',
          votos: 900,
        ),
        _manga(4, 'Ataque a los titanes', tipo: 'Novel', votos: 999),
      ],
    ).buscar('ataque a los titanes');
    expect(r.map((m) => m.id), [3, 2, 1]);
    expect(r.first.titulo, 'Ataque a los titanes');
    expect(r.first.original, 'Shingeki no Kyojin');
  });

  test('el catálogo pone la editorial y la web, la carátula', () {
    const fichas = [
      FichaCatalogo(titulo: 'Kagurabachi', editorial: 'Planeta', publicados: 7),
      FichaCatalogo(titulo: 'Kagura, otra', editorial: 'Norma'),
      FichaCatalogo(titulo: 'Nada que ver', editorial: 'Norma'),
    ];
    final r = juntarConCatalogo('kagura', fichas, const [
      MangaEncontrado(id: 1, titulo: 'Kagura', votos: 9),
      MangaEncontrado(id: 2, titulo: 'Kagurabachi', cartel: 'c'),
    ]);
    expect(r.map((m) => m.titulo), ['Kagura', 'Kagurabachi', 'Kagura, otra']);
    expect((r[1].id, r[1].editorial, r[1].cartel), (2, 'Planeta', 'c'));
    expect(r[1].publicados, 7);
  });

  test('busca anime por su título español', () async {
    final pedidos = <String>[];
    final kitsu = Kitsu(
      cliente: MockClient((r) async {
        final q = r.url.queryParameters;
        if (r.url.host == 'www.wikidata.org') {
          return _json(
            q['action'] == 'wbsearchentities'
                ? {
                    'search': [
                      {
                        'id': 'Q1',
                        'match': {'text': 'El viaje de Chihiro'},
                      },
                      {
                        'id': 'Q2',
                        'match': {'text': 'El viaje de Chihiro (libro)'},
                      },
                    ],
                  }
                : {
                    'entities': {
                      'Q1': {
                        'labels': {
                          'en': {'value': 'Spirited Away'},
                          'ja': {'value': '千と千尋の神隠し'},
                        },
                      },
                      'Q2': {
                        'labels': {
                          'en': {'value': 'Otra cosa'},
                        },
                      },
                    },
                  },
          );
        }
        final texto = q['filter[text]']!;
        pedidos.add(texto);
        return _json({
          'data': texto == 'Spirited Away'
              ? [
                  _anime('9', 'Spirited Something'),
                  _anime(
                    '7',
                    'Sen to Chihiro no Kamikakushi',
                    titulos: {'ja_jp': '千と千尋の神隠し'},
                    tipo: 'movie',
                    episodios: 1,
                  ),
                ]
              : [_anime('5', 'Ruido'), _anime('6', 'Vídeo', tipo: 'music')],
        });
      }),
    );
    final r = await kitsu.buscar('el viaje de chihiro');
    expect(pedidos, ['el viaje de chihiro', 'Spirited Away']);
    expect(r.map((a) => a.kitsuId), [7]);
    expect(r.first.titulo, 'El viaje de Chihiro');
    expect((r.first.tipo, r.first.episodios), (TipoAnime.peli, null));
  });

  test('Kitsu dice cuándo sale el siguiente episodio', () async {
    final kitsu = Kitsu(
      cliente: MockClient(
        (_) async =>
            _json({'data': _anime('3', 'X', siguiente: '2027-01-04T12:00:00')}),
      ),
    );
    final a = await kitsu.completar(
      const Anime(id: '1', titulo: 'Mi título', kitsuId: 3, vistos: 4),
    );
    expect((a.titulo, a.vistos, a.episodios), ('Mi título', 4, 12));
    expect(a.estreno!.fecha, DateTime(2027, 1, 4));
  });

  /// Como contesta Kitsu: cada ficha con sus secuelas.
  Kitsu kitsuDe(
    Map<int, Map<String, Object?>> fichas,
    Map<int, List<int>> secuelas, {
    List<int>? encontradas,
    List<Uri>? pedidas,
  }) => Kitsu(
    cliente: MockClient((r) async {
      pedidas?.add(r.url);
      final ids = r.url.queryParameters['filter[id]'];
      final salen = ids == null
          ? (encontradas ?? fichas.keys.toList())
          : [for (final i in ids.split(',')) int.parse(i)];
      final incluidas = <Object>[];
      final datos = [
        for (final i in salen)
          {
            ...fichas[i]!,
            'relationships': {
              'mediaRelationships': {
                'data': [
                  for (final MapEntry(key: a, value: bs) in secuelas.entries)
                    for (final b in bs)
                      if (a == i || b == i)
                        () {
                          final otra = a == i ? b : a;
                          incluidas
                            ..add({
                              'type': 'mediaRelationships',
                              'id': '$i-$otra',
                              'attributes': {
                                'role': a == i ? 'sequel' : 'prequel',
                              },
                              'relationships': {
                                'destination': {
                                  'data': {'type': 'anime', 'id': '$otra'},
                                },
                              },
                            })
                            ..add({'type': 'anime', ...fichas[otra]!});
                          return {
                            'type': 'mediaRelationships',
                            'id': '$i-$otra',
                          };
                        }(),
                ],
              },
            },
          },
      ];
      return _json({'data': datos, 'included': incluidas});
    }),
  );

  Map<String, Object?> parte(
    int id,
    String titulo,
    int? episodios,
    int anio, {
    String tipo = 'TV',
  }) {
    final f = _anime('$id', titulo, episodios: episodios, tipo: tipo);
    (f['attributes']! as Map)['startDate'] = '$anio-04-01';
    return f;
  }

  final titanes = {
    1: parte(1, 'Titan', 25, 2013),
    2: parte(2, 'Titan Season 2', 12, 2017),
    3: parte(3, 'Titan Season 3', 12, 2018),
    4: parte(4, 'Titan Season 3 Part 2', 10, 2019),
    5: parte(5, 'Titan: The Final Season', 16, 2020),
    6: parte(6, 'Titan: La peli', 1, 2015, tipo: 'movie'),
    7: parte(7, 'Titan PV', 1, 2020, tipo: 'ONA'),
    8: parte(8, 'Titan Junior', 12, 2015),
  };
  const enlaces = {
    1: [2],
    2: [3],
    3: [4],
    4: [5],
  };

  test('un anime sale una vez, con sus temporadas dentro', () async {
    final r = await kitsuDe(titanes, enlaces).buscar('titan');
    expect(r.map((a) => a.titulo), ['Titan', 'Titan: La peli', 'Titan Junior']);
    // La tercera va en dos fichas, pero es una sola.
    expect(r.first.temporadas.map((t) => t.episodios), [25, 12, 22, 16]);
    expect((r.first.episodios, r.first.anio), (75, 2013));
  });

  test('Naruto y Naruto Shippuden son dos', () async {
    final r = await kitsuDe(
      {
        1: parte(1, 'Naruto', 220, 2002),
        2: parte(2, 'Naruto Shippuden', 500, 2007),
      },
      const {
        1: [2],
      },
    ).buscar('naruto');
    expect(r, hasLength(2));
  });

  Map<String, Object?> baki(int id, String t, int n, int anio, String ingles) {
    final f = parte(id, t, n, anio, tipo: 'ONA');
    (f['attributes']! as Map)['titles'] = {'en': ingles};
    return f;
  }

  final bakis = {
    1: baki(1, 'Baki', 26, 2018, 'Baki'),
    2: baki(2, 'Baki: Dai Raitaisai-hen', 13, 2020, 'Baki: The Great Raitai'),
    3: baki(3, 'Hanma Baki: Son of Ogre', 12, 2021, 'Baki Hanma: Son of Ogre'),
    4: baki(
      4,
      'Hanma Baki: Son of Ogre 2',
      27,
      2023,
      'Baki Hanma: Son of Ogre Season 2',
    ),
    5: baki(5, 'Baki-dou', 13, 2026, 'BAKI-DOU: The Invincible Samurai'),
    6: baki(
      6,
      'BAKI-DOU Part 2',
      12,
      2026,
      'BAKI-DOU: The Invincible Samurai Part 2',
    ),
  };
  const enlacesBaki = {
    1: [2],
    2: [3],
    3: [4],
    4: [5],
    5: [6],
  };

  test('Baki, Baki Hanma y Baki-Dou son tres', () async {
    final r = await kitsuDe(bakis, enlacesBaki).buscar('baki');
    expect(r.map((a) => (a.kitsuId, a.episodios)), {(1, 39), (3, 39), (5, 25)});
    expect(r.map((a) => a.temporadas.length), [2, 2, 1]);
  });

  test('«Baki the Grappler II» sí es otra temporada', () async {
    final r = await kitsuDe(
      {
        1: parte(1, 'Baki the Grappler', 24, 2001),
        2: parte(2, 'Baki the Grappler II', 24, 2001),
      },
      const {
        1: [2],
      },
    ).buscar('baki');
    expect(r.single.temporadas.map((t) => t.titulo), [null, null]);
  });

  test('si estaban juntas en Baki, se separan con lo visto', () async {
    final c = (await Mundo.nuevo()).coleccion;
    await c.ponerAnime(
      const Anime(
        id: 'a',
        titulo: 'Baki',
        kitsuId: 1,
        episodios: 103,
        vistos: 70,
        estado: EstadoAnime.viendo,
        temporadas: [
          Temporada(episodios: 26, ids: [1]),
          Temporada(episodios: 13, ids: [2]),
          Temporada(episodios: 12, ids: [3]),
          Temporada(episodios: 27, ids: [4]),
          Temporada(episodios: 25, ids: [5, 6]),
        ],
      ),
    );
    await c.actualizarAnimes((_) => kitsuDe(bakis, enlacesBaki));
    final r = {for (final a in c.animes) a.titulo: (a.vistos, a.estado)};
    // De Baki-Dou no había visto nada: no se la inventa.
    expect(r, {
      'Baki': (39, EstadoAnime.vista),
      'Baki Hanma: Son of Ogre': (31, EstadoAnime.viendo),
    });
  });

  test('una errata no esconde la serie que se busca', () async {
    final k = kitsuDe({
      1: parte(1, 'Fullmetal Alchemist: Brotherhood', 64, 2009),
      2: parte(2, 'Fullmetal Alchemist', 51, 2003),
    }, const {});
    for (final t in [
      'full metal alchemist brotherhod',
      'alquemist broderhood',
    ]) {
      expect((await k.buscar(t)).map((a) => a.kitsuId), [1], reason: t);
    }
    expect(casi('naruto', 'Boruto'), isFalse);
  });

  test('«full metal» también busca «fullmetal»', () async {
    final pedidos = <String>[];
    final k = Kitsu(
      cliente: MockClient((r) async {
        final q = r.url.queryParameters['filter[text]']!;
        pedidos.add(q);
        return _json({
          'data': [
            parte(2, 'Fullmetal Alchemist', 51, 2003),
            if (q.startsWith('fullmetal'))
              parte(1, 'Fullmetal Alchemist: Brotherhood', 64, 2009),
          ],
        });
      }),
    );
    final r = await k.buscar('full metal alchemist brotherhod');
    expect(r.map((a) => a.kitsuId), [1]);
    expect(pedidos, contains('fullmetal alchemist brotherhod'));
    final todas = await k.buscar('full metal alchemist');
    expect(todas.map((a) => a.kitsuId), {1, 2});
  });

  test('acepta las carátulas nuevas de Kitsu', () {
    const u =
        'https://kitsu-production-media.s3.us-west-002.backblazeb2.com/a.png?X-Amz-Date=1';
    expect(direccionCaratula(u), u);
    expect(direccionCaratula('https://otra.s3.backblazeb2.com/a.png'), isNull);
  });

  test('una temporada con nombre propio lo dice', () async {
    final r = await kitsuDe(
      {
        1: parte(1, 'Tokyo Ghoul', 12, 2014),
        2: parte(2, 'Tokyo Ghoul Season 2', 12, 2015),
        3: parte(3, 'Tokyo Ghoul:re', 12, 2018),
      },
      const {
        1: [2],
        2: [3],
      },
    ).buscar('tokyo ghoul');
    expect(r.single.temporadas.map((t) => t.titulo), [
      null,
      null,
      'Tokyo Ghoul:re',
    ]);
  });

  test('JoJo: «Part 4» es otra temporada, no media', () async {
    final r = await kitsuDe(
      {
        1: parte(1, 'JoJo', 26, 2012),
        2: parte(2, 'JoJo Part 4: Diamond', 39, 2016),
      },
      const {
        1: [2],
      },
    ).buscar('jojo');
    expect(r.single.temporadas.map((t) => t.episodios), [26, 39]);
  });

  test('las temporadas guardadas sueltas se juntan sin perder nada', () async {
    final c = (await Mundo.nuevo()).coleccion;
    await c.ponerAnime(
      const Anime(
        id: 'a',
        titulo: 'Titan',
        kitsuId: 1,
        episodios: 25,
        vistos: 25,
        estado: EstadoAnime.vista,
        nota: 9,
      ),
    );
    await c.ponerAnime(
      const Anime(
        id: 'b',
        titulo: 'Titan Season 3',
        kitsuId: 3,
        episodios: 12,
        vistos: 4,
        estado: EstadoAnime.viendo,
      ),
    );
    await c.actualizarAnimes((_) => kitsuDe(titanes, enlaces));
    final a = c.animes.single;
    expect((a.titulo, a.nota, a.estado), ('Titan', 9, EstadoAnime.viendo));
    expect(a.vistos, 25 + 12 + 4);
    expect(a.episodio(a.vistos), 'T3 E4');
    expect(Anime.desdeJson(a.aJson()).aJson(), a.aJson());
  });

  testWidgets('tocar una ficha mientras se junta no pierde nada', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.ponerAnime(
      const Anime(
        id: 'a',
        titulo: 'Titan',
        kitsuId: 1,
        episodios: 25,
        vistos: 25,
      ),
    );
    await c.ponerAnime(
      const Anime(
        id: 'b',
        titulo: 'Titan Season 2',
        kitsuId: 2,
        episodios: 12,
        vistos: 4,
        estado: EstadoAnime.viendo,
      ),
    );
    await t.pumpWidget(m.app);
    await t.tap(find.text('Anime'));
    await t.pumpAndSettle();
    await t.tap(find.text('Titan Season 2'));
    await t.pumpAndSettle();
    // Por detrás, su anime la recoge.
    final a = c.animePorId('a')!;
    await c.completarAnime(
      a,
      a.copia(
        episodios: () => 37,
        temporadas: const [
          Temporada(episodios: 25, ids: [1]),
          Temporada(episodios: 12, ids: [2]),
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(ChoiceChip, '9'));
    await t.tap(find.widgetWithText(ChoiceChip, '9'));
    await t.pumpAndSettle();
    final r = c.animes.single;
    expect((r.id, r.nota, r.vistos, r.temporadas.length), ('a', 9, 29, 2));
  });

  test('una temporada nueva no se da por vista', () {
    const a = Anime(
      id: '1',
      titulo: 'X',
      estado: EstadoAnime.vista,
      vistos: 12,
      episodios: 24,
      temporadas: [Temporada(episodios: 12), Temporada(episodios: 12)],
    );
    expect(a.nuevos, 12);
    expect(a.conUnoMas(hoyDePrueba).estado, EstadoAnime.viendo);
    expect(a.episodio(13), 'T2 E1');
  });

  testWidgets('marcar temporadas y episodios', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.ponerAnime(
      const Anime(
        id: '1',
        titulo: 'Prueba',
        episodios: 24,
        temporadas: [Temporada(episodios: 12), Temporada(episodios: 12)],
      ),
    );
    await t.pumpWidget(m.app);
    await t.tap(find.text('Anime'));
    await t.pumpAndSettle();
    await t.tap(find.text('Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Temporada 1: vista entera'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Temporada 2'));
    await t.tap(find.text('Temporada 2'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.bySemanticsLabel('Episodio 3'));
    await t.tap(find.bySemanticsLabel('Episodio 3'));
    await t.pumpAndSettle();
    final a = m.coleccion.animes.single;
    expect((a.vistos, a.estado), (15, EstadoAnime.viendo));
    // Quitar la primera quita la segunda: se puede deshacer.
    await t.ensureVisible(find.byTooltip('Temporada 1: quitar'));
    await t.tap(find.byTooltip('Temporada 1: quitar'));
    await t.pumpAndSettle();
    expect(m.coleccion.animes.single.vistos, 0);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(m.coleccion.animes.single.vistos, 15);
    await t.tap(find.byTooltip('Atrás'));
    await t.pumpAndSettle();
    expect(find.text('Vas por T2 E3'), findsOneWidget);
  });

  test('las series sin carátula la reciben solas, una vez', () async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.poner(const Serie(id: '1', titulo: 'Monster', tengo: {1}));
    await c.poner(const Serie(id: '2', titulo: 'Inventada'));
    final pedidos = <String>[];
    final caratulas = Caratulas(
      c,
      m.prefs,
      respaldo: Kitsu(cliente: MockClient((_) async => _json({'data': []}))),
      fuente: _mangas((texto) {
        pedidos.add(texto);
        return [
          _manga(1, 'Monster', votos: 5),
          _manga(2, 'Monster', votos: 500),
          _manga(3, 'Monster Girl'),
        ];
      }),
    );
    addTearDown(caratulas.dispose);
    await caratulas.revisar();
    await caratulas.revisar();
    expect(pedidos, ['Inventada', 'Monster']);
    expect(c.porId('1')!.mangaUpdatesId, 2);
    expect(c.porId('1')!.tengo, {1});
    expect(c.porId('2')!.cartel, isNull);
  });

  test('solo carga imágenes de sitios conocidos', () {
    const mu = 'https://cdn.mangaupdates.com/image/i1.jpg';
    expect(direccionCaratula(mu), mu);
    expect(direccionCaratula('/x.jpg'), startsWith('https://image.tmdb.org/'));
    for (final malo in [
      null,
      'http://cdn.mangaupdates.com/i.jpg',
      'https://malo.example/mangaupdates.com.jpg',
      'https://xmangaupdates.com/i.jpg',
    ]) {
      expect(direccionCaratula(malo), isNull);
    }
  });

  testWidgets('buscar un manga, tocarlo y decir por dónde vas', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await t.pumpWidget(
      MaterialApp(
        home: BuscarManga(
          coleccion: c,
          fuente: _mangas(
            (_) => [
              _manga(1, 'Prueba', imagen: false),
              _manga(2, 'Prueba dos', imagen: false),
            ],
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'prueba');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await t.tap(find.text('Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.text('6'));
    await t.pumpAndSettle();
    await t.tap(find.text('4'));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir con 5 tomos'));
    await t.pumpAndSettle();
    expect(c.series.single.tengo, {1, 2, 3, 5, 6});
    expect(c.series.single.mangaUpdatesId, 1);
    // Sigue en la lista, para añadir el siguiente.
    expect(find.text('La tienes: 5 tomos'), findsOneWidget);
    expect(find.text('Prueba dos'), findsOneWidget);

    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(c.series, isEmpty);
  });

  testWidgets('marcar un anime como visto con un toque', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await t.pumpWidget(
      MaterialApp(
        home: BuscarAnime(
          coleccion: c,
          ajustes: m.ajustes,
          fuente: Kitsu(
            cliente: MockClient(
              (_) async => _json({
                'data': [_anime('1', 'Prueba', episodios: 24)],
              }),
            ),
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'prueba');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ya la he visto: Prueba'));
    await t.pumpAndSettle();
    final a = c.animes.single;
    expect((a.estado, a.vistos, a.kitsuId), (EstadoAnime.vista, 24, 1));
    expect(find.text('Vista'), findsOneWidget);

    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(c.animes, isEmpty);

    await t.tap(find.byTooltip('Quiero verla: Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ya la he visto: Prueba'));
    await t.pumpAndSettle();
    expect(c.animes.single.estado, EstadoAnime.vista);
  });

  test('una serie terminada dice cuántos tomos tiene', () async {
    Future<int?> con(Object estado, {bool completa = true}) => MangaUpdates(
      cliente: MockClient(
        (_) async => _json({'status': estado, 'completed': completa}),
      ),
    ).tomosEnTotal(1);
    expect(await con('27 Volumes (Complete)\n\n18 Volumes (Kanzenban)'), 27);
    expect(await con('1 Volume (Complete)'), 1);
    expect(await con('Oneshot (Complete)'), 1);
    expect(await con('13 Volumes (Ongoing)', completa: false), isNull);
    expect(await con(7), isNull);
  });

  test('si nadie se llama así, prueba con el nombre propio', () async {
    final r = await _mangas(
      (texto) => texto == 'Kiyoshi'
          ? [_manga(2, 'Kiyoshi the Exorcist'), _manga(3, 'Otra cosa')]
          : [_manga(1, 'Ao no Exorcist')],
    ).buscar('Kiyoshi el exorcista');
    expect(r.map((m) => m.id), [2, 1]);
  });

  test(
    'un servidor ocupado no deja series sin carátula para siempre',
    () async {
      final m = await Mundo.nuevo();
      await m.coleccion.poner(const Serie(id: '1', titulo: 'Monster'));
      var ocupado = true;
      final caratulas = Caratulas(
        m.coleccion,
        m.prefs,
        respaldo: Kitsu(cliente: MockClient((_) async => _json({'data': []}))),
        fuente: MangaUpdates(
          cliente: MockClient(
            (_) async => ocupado
                ? http.Response('', 429)
                : _json({
                    'results': [_manga(1, 'Monster')],
                  }),
          ),
        ),
      );
      addTearDown(caratulas.dispose);
      await caratulas.revisar();
      expect(m.coleccion.series.single.cartel, isNull);
      ocupado = false;
      await caratulas.revisar();
      expect(m.coleccion.series.single.cartel, isNotNull);
    },
  );

  test('deshacer un anime no pisa lo que se tocó después', () async {
    final c = (await Mundo.nuevo()).coleccion;
    const antes = Anime(id: '1', titulo: 'A', episodios: 12, vistos: 3);
    await c.ponerAnime(antes.conEstado(EstadoAnime.vista));
    await c.ponerAnime(c.animes.single.copia(nota: () => 9));
    await c.desmarcarAnime(antes);
    final a = c.animes.single;
    expect((a.estado, a.vistos, a.nota), (EstadoAnime.pendiente, 3, 9));
    await c.quitarAnime('1');
    await c.desmarcarAnime(antes);
    expect(c.animes, isEmpty);
  });

  test('mezclar con el catálogo no entierra lo más probable', () {
    final r = juntarConCatalogo('Kiyoshi el exorcista', const [], const [
      MangaEncontrado(id: 2, titulo: 'Kiyoshi the Exorcist', votos: 3),
      MangaEncontrado(id: 1, titulo: 'Ao no Exorcist', votos: 900),
    ]);
    expect(r.map((m) => m.id), [2, 1]);
  });

  testWidgets('sin red dice que la lista está a medias', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.usarCatalogo(
      const Catalogo([FichaCatalogo(titulo: 'Prueba', editorial: 'Norma')]),
    );
    await t.pumpWidget(
      MaterialApp(
        home: BuscarManga(
          coleccion: m.coleccion,
          fuente: MangaUpdates(
            cliente: MockClient((_) async => throw http.ClientException('no')),
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'prueba');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.text('Prueba'), findsOneWidget);
    expect(find.textContaining('No he podido conectar'), findsOneWidget);
  });
}
