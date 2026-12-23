import 'package:http/http.dart' as http;

import '../modelo/anime.dart';
import '../modelo/fechas.dart';
import '../modelo/fusion.dart' show normalizar;
import '../modelo/parecido.dart';
import 'manga_updates.dart' show MangaEncontrado;
import 'red.dart';
import 'wikidata.dart';

/// De dónde salen los animes: buscar por título y poner una ficha al día.
abstract interface class FuenteAnime {
  Future<List<Anime>> buscar(String texto);

  /// Devuelve [a] con los datos al día y sin tocar lo del usuario.
  Future<Anime> completar(Anime a);

  void cerrar();
}

/// Series y pelis de Kitsu, que se puede consultar sin clave.
class Kitsu implements FuenteAnime {
  Kitsu({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  static const _campos =
      'titles,canonicalTitle,abbreviatedTitles,startDate,posterImage,'
      'episodeCount,subtype,nextRelease,userCount,mediaRelationships';

  @override
  void cerrar() => _cliente.close();

  /// Las fichas que cumplen [filtro], con lo que se sabe de sus secuelas.
  Future<(List<_Ficha>, _Mapa)> _pedir(Map<String, String> filtro) async {
    final json = await pedirJson(
      _cliente,
      Uri.https('kitsu.io', '/api/edge/anime', {
        'fields[anime]': _campos,
        'fields[mediaRelationships]': 'role,destination',
        'include': 'mediaRelationships.destination',
        'page[limit]': '20',
        ...filtro,
      }),
      fuente: 'Kitsu',
      cabeceras: const {'Accept': 'application/vnd.api+json'},
    );
    final datos = switch (json['data']) {
      final List l => l,
      final Object uno => [uno],
      null => const [],
    };
    final mapa = _Mapa();
    final relaciones = <String, Map>{};
    for (final r in json['included'] as List? ?? const []) {
      if (r is! Map) continue;
      if (r['type'] == 'mediaRelationships') {
        relaciones['${r['id']}'] = r;
      } else if (r['type'] == 'anime') {
        mapa.apuntar(_Ficha.leer(r.cast()));
      }
    }
    final fichas = <_Ficha>[];
    for (final r in datos.cast<Map>()) {
      final f = _Ficha.leer(r.cast());
      if (f == null) continue;
      fichas.add(f);
      mapa.apuntar(f);
      if (r case {
        'relationships': {'mediaRelationships': {'data': final List suyas}},
      }) {
        for (final s in suyas) {
          if (relaciones['${(s as Map)['id']}'] case {
            'attributes': {'role': 'sequel' || 'prequel'},
            'relationships': {
              'destination': {'data': {'type': 'anime', 'id': final otro}},
            },
          }) {
            mapa.unir(f.id, int.parse('$otro'));
          }
        }
      }
    }
    return (fichas, mapa);
  }

  @override
  Future<List<Anime>> buscar(String texto) async {
    final (directos, mapa) = await _buscarJuntando(texto);
    final buenos = _obras(texto, [
      for (final f in directos)
        if (f.cercania(texto) < 3) f,
    ], mapa);
    // Si alguno se llama así, los que solo se parecen estorban.
    if (buenos.isNotEmpty) return buenos;
    final conErratas = [
      for (final f in directos)
        if ([f.principal, ...f.titulos].any((t) => casi(texto, t))) f,
    ];
    if (conErratas.isNotEmpty) return _obras(texto, conErratas, mapa);
    // Nadie se llama así: puede ser el título español.
    final List<Traduccion> traducciones;
    try {
      traducciones = await traducir(texto, _cliente);
    } on ErrorBusqueda {
      return _obras(texto, directos, mapa);
    }
    final encontrados = <int, Anime>{};
    for (final t in traducciones.take(3)) {
      final (fichas, suyo) = await _buscar(t.original);
      final exactas = [
        for (final f in fichas)
          if (t.nombres.any((n) => f.cercania(n) == 0)) f,
      ];
      for (final a in _obras(t.original, exactas, suyo)) {
        encontrados.putIfAbsent(a.kitsuId!, () => a.copia(titulo: t.espanol));
      }
      if (exactas.isEmpty) continue;
      // Y detrás, las que se llaman igual y algo más.
      final parientes = [
        for (final f in fichas)
          if (!exactas.contains(f) && f.cercania(t.original) < 2) f,
      ];
      if (parientes.isEmpty) continue;
      for (final a in _obras(t.original, parientes, suyo)) {
        encontrados.putIfAbsent(a.kitsuId!, () => a);
      }
    }
    if (encontrados.isNotEmpty) return [...encontrados.values];
    return _obras(texto, directos, mapa);
  }

  Future<(List<_Ficha>, _Mapa)> _buscar(String texto) async {
    final (fichas, mapa) = await _pedir({'filter[text]': texto});
    return (_ordenadas(texto, fichas), mapa);
  }

  static List<_Ficha> _ordenadas(String texto, List<_Ficha> fichas) => ordenar(
    texto,
    fichas,
    titulo: (f) => mejorTitulo(texto, f.principal, f.titulos),
    fama: (f) => f.fama,
    famaManda: true,
  );

  /// Kitsu no encuentra «Fullmetal Alchemist: Brotherhood» si se escribe «full
  /// metal», ni «Dandadan» como «dan da dan»: se prueba también junto.
  Future<(List<_Ficha>, _Mapa)> _buscarJuntando(String texto) async {
    final (directos, mapa) = await _buscar(texto);
    final palabras = texto.trim().split(RegExp(r'\s+'));
    const articulos = {'el', 'la', 'los', 'las', 'un', 'una', 'the', 'a'};
    if (palabras.length < 2 || articulos.contains(palabras[0].toLowerCase())) {
      return (directos, mapa);
    }
    final formas = {
      [palabras[0] + palabras[1], ...palabras.skip(2)].join(' '),
      if (palabras.length == 3) palabras.join(),
    };
    final fichas = {for (final f in directos) f.id: f};
    await Future.wait([
      for (final forma in formas)
        () async {
          try {
            final (otras, suyo) = await _buscar(forma);
            mapa.juntar(suyo);
            for (final f in otras) {
              fichas[f.id] ??= f;
            }
          } on ErrorBusqueda {
            // Vale con lo que ya se ha encontrado.
          }
        }(),
    ]);
    return (_ordenadas(texto, [...fichas.values]), mapa);
  }

  /// Las fichas, con las temporadas de cada anime juntas en uno solo.
  List<Anime> _obras(String texto, List<_Ficha> fichas, _Mapa mapa) {
    final obras = <int, Anime>{};
    final extras = <Anime>[];
    for (final f in fichas) {
      if (f.clase == _Clase.extra) {
        // Anuncios, cortos y especiales: solo si se han pedido por su nombre.
        if (f.cercania(texto) == 0) extras.add(_obra(texto, [f]));
        continue;
      }
      final partes = mapa.temporadasDe(f);
      obras.putIfAbsent(partes.first.id, () => _obra(texto, partes));
    }
    // El que se llama justo así tapa a sus anuncios, que se llaman igual.
    final exacta = obras.values.any((a) => parecido(texto, a.titulo) == 0);
    final todas = [...obras.values, if (!exacta) ...extras];
    return todas.isNotEmpty || fichas.isEmpty
        ? todas
        : [
            for (final f in fichas) _obra(texto, [f]),
          ];
  }

  static Anime _obra(String texto, List<_Ficha> partes) {
    final f = partes.first;
    final peli = f.tipo == TipoAnime.peli;
    final temporadas = peli ? const <Temporada>[] : _temporadas(partes);
    return Anime(
      id: '',
      kitsuId: f.id,
      titulo: texto.isEmpty
          ? f.ingles ?? f.principal
          : mejorTitulo(texto, f.principal, f.titulos),
      tipo: f.tipo,
      anio: f.empieza?.year,
      cartel: f.cartel,
      temporadas: temporadas,
      episodios: peli ? null : _suma(temporadas),
      estreno: _estreno(partes, temporadas.length),
    );
  }

  static int? _suma(List<Temporada> temporadas) =>
      temporadas.any((t) => t.episodios == null)
      ? null
      : temporadas.fold<int>(0, (n, t) => n + t.episodios!);

  static List<Temporada> _temporadas(List<_Ficha> partes) {
    final lista = <Temporada>[];
    var titulos = <String>{};
    for (final f in partes) {
      if (lista.isNotEmpty && f.esSegundaParteDe(titulos)) {
        final t = lista.removeLast();
        lista.add(
          Temporada(
            anio: t.anio,
            ids: [...t.ids, f.id],
            titulo: t.titulo,
            episodios: t.episodios == null || f.episodios == null
                ? null
                : t.episodios! + f.episodios!,
          ),
        );
      } else {
        titulos = {
          for (final t in [f.principal, ...f.titulos]) normalizar(t),
        };
        lista.add(
          Temporada(
            episodios: f.episodios,
            anio: f.empieza?.year,
            ids: [f.id],
            titulo: lista.isEmpty ? null : f.nombrePropio(partes.first),
          ),
        );
      }
    }
    return lista;
  }

  static Estreno? _estreno(List<_Ficha> partes, int temporadas) {
    final f = partes.last;
    if (f.tipo == TipoAnime.peli) {
      return f.empieza == null
          ? null
          : Estreno(fecha: f.empieza!, etiqueta: 'Estreno');
    }
    final sale = f.siguiente ?? f.empieza;
    if (sale == null) return null;
    return Estreno(
      fecha: sale,
      etiqueta: f.siguiente == null
          ? (temporadas > 1 ? 'Temporada $temporadas' : 'Estreno')
          : 'Episodio nuevo',
    );
  }

  @override
  Future<Anime> completar(Anime a) async {
    final id = a.kitsuId;
    if (id == null) return a;
    final mapa = _Mapa();
    final vistas = <int>{};
    var pendientes = {id, for (final t in a.temporadas) ...t.ids};
    // Cada vuelta descubre las secuelas de las secuelas.
    for (var i = 0; i < 6 && pendientes.isNotEmpty; i++) {
      final tanda = pendientes.take(20).toList();
      final (_, mas) = await _pedir({'filter[id]': tanda.join(',')});
      vistas.addAll(tanda);
      mapa.juntar(mas);
      pendientes = mapa.cadena(id).difference(vistas);
    }
    final f = mapa.fichas[id];
    if (f == null) return a;
    if (f.tipo == TipoAnime.peli || f.clase == _Clase.extra) {
      final n = _obra(a.titulo, [f]);
      return a.copia(
        episodios: () => n.episodios ?? a.episodios,
        anio: () => n.anio ?? a.anio,
        cartel: () => n.cartel ?? a.cartel,
        estreno: () => n.estreno,
        temporadas: n.temporadas,
      );
    }
    final partes = mapa.temporadasDe(f);
    final n = _obra(a.titulo, partes);
    // Lo que se guardó como «temporada 2» pasa a ser el anime entero.
    final cual = n.temporadas.indexWhere((t) => t.ids.contains(id));
    final suelta = a.temporadas.isEmpty && cual > 0;
    return a.copia(
      kitsuId: n.kitsuId,
      titulo: suelta
          ? partes.first.principal
          : (a.titulo.isEmpty ? n.titulo : null),
      vistos: suelta && a.vistos > 0 ? n.antesDe(cual) + a.vistos : null,
      episodios: () => n.episodios,
      anio: () => n.anio ?? a.anio,
      cartel: () => n.cartel ?? a.cartel,
      estreno: () => n.estreno,
      temporadas: n.temporadas,
    );
  }

  /// Título -> carátula. Kitsu suele tener la del primer tomo, y MangaUpdates
  /// la del último que ha salido en Japón.
  Future<Map<String, String>> carteles(String texto) async => {
    for (final f in (await _mangas(texto)).reversed)
      if (f.cartel case final cartel?)
        for (final t in [f.principal, ...f.titulos]) normalizar(t): cartel,
  };

  /// Mangas, para cuando MangaUpdates no tiene la carátula.
  Future<List<MangaEncontrado>> mangas(String texto) async => ordenar(
    texto,
    [
      for (final f in await _mangas(texto))
        MangaEncontrado(
          titulo: mejorTitulo(texto, f.principal, f.titulos),
          original: f.principal,
          cartel: f.cartel,
          anio: f.empieza?.year,
          votos: f.fama,
        ),
    ],
    titulo: (m) => m.titulo,
    fama: (m) => m.votos,
  );

  Future<List<_Ficha>> _mangas(String texto) async {
    final json = await pedirJson(
      _cliente,
      Uri.https('kitsu.io', '/api/edge/manga', {
        'fields[manga]':
            'titles,canonicalTitle,abbreviatedTitles,startDate,posterImage,'
            'subtype,userCount',
        'filter[text]': texto,
        'page[limit]': '20',
      }),
      fuente: 'Kitsu',
      cabeceras: const {'Accept': 'application/vnd.api+json'},
    );
    return [
      for (final r in (json['data'] as List? ?? const []).cast<Map>())
        if (!const {
          'novel',
          'doujin',
        }.contains((r['attributes'] as Map)['subtype']))
          ?_Ficha.leer(r.cast()),
    ];
  }
}

/// Qué es cada ficha: las temporadas se juntan y los extras se esconden.
enum _Clase { serie, peli, extra }

/// Qué fichas se conocen y cuáles son secuela de cuáles.
class _Mapa {
  final fichas = <int, _Ficha>{};
  final _vecinas = <int, Set<int>>{};

  void apuntar(_Ficha? f) {
    if (f != null) fichas[f.id] = f;
  }

  void unir(int a, int b) {
    (_vecinas[a] ??= {}).add(b);
    (_vecinas[b] ??= {}).add(a);
  }

  void juntar(_Mapa otro) {
    fichas.addAll(otro.fichas);
    otro._vecinas.forEach((a, suyas) => (_vecinas[a] ??= {}).addAll(suyas));
  }

  /// Todo lo que va antes o después de [id], también pasando por pelis.
  Set<int> cadena(int id) {
    final dentro = {id};
    final cola = [id];
    while (cola.isNotEmpty) {
      for (final v in _vecinas[cola.removeLast()] ?? const <int>{}) {
        if (fichas.containsKey(v) && dentro.add(v)) cola.add(v);
      }
    }
    return dentro;
  }

  /// Las temporadas del anime de [f], en orden. Si [f] no es de ninguno, ella
  /// sola.
  List<_Ficha> temporadasDe(_Ficha f) {
    if (f.clase != _Clase.serie) return [f];
    final series =
        [
          for (final id in cadena(f.id))
            if (fichas[id] case final x? when x.clase == _Clase.serie) x,
        ]..sort((a, b) {
          final sin = DateTime(9999);
          final dia = (a.empieza ?? sin).compareTo(b.empieza ?? sin);
          return dia != 0 ? dia : a.id - b.id;
        });
    final obras = <List<_Ficha>>[];
    for (final x in series) {
      final suya = obras.where((o) => x.esTemporadaDe(o.first)).firstOrNull;
      suya == null ? obras.add([x]) : suya.add(x);
    }
    return obras.firstWhere(
      (o) => o.any((x) => x.id == f.id),
      orElse: () => [f],
    );
  }
}

class _Ficha {
  const _Ficha({
    required this.id,
    required this.principal,
    required this.titulos,
    required this.tipo,
    required this.clase,
    required this.fama,
    this.ingles,
    this.empieza,
    this.cartel,
    this.episodios,
    this.siguiente,
  });

  final int id;
  final String principal;
  final List<String> titulos;
  final String? ingles;
  final TipoAnime tipo;
  final _Clase clase;
  final int fama;
  final DateTime? empieza;
  final String? cartel;
  final int? episodios;
  final DateTime? siguiente;

  static _Ficha? leer(Map<String, dynamic> r) {
    final id = int.tryParse('${r['id']}');
    final a = r['attributes'];
    if (id == null || a is! Map || a['subtype'] == 'music') return null;
    final titulos = [
      ...(a['titles'] as Map? ?? const {}).values.whereType<String>(),
      ...(a['abbreviatedTitles'] as List? ?? const []).whereType<String>(),
    ];
    final principal = a['canonicalTitle'] as String? ?? titulos.firstOrNull;
    if (principal == null) return null;
    final imagenes = a['posterImage'] as Map? ?? const {};
    return _Ficha(
      id: id,
      principal: principal,
      titulos: titulos,
      ingles:
          ((a['titles'] as Map?)?['en'] ?? (a['titles'] as Map?)?['en_us'])
              as String?,
      tipo: a['subtype'] == 'movie' ? TipoAnime.peli : TipoAnime.serie,
      clase: switch (a['subtype']) {
        'movie' => _Clase.peli,
        'TV' => _Clase.serie,
        // En internet se estrenan series enteras, pero también anuncios.
        'ONA' when (a['episodeCount'] as int? ?? 0) > 3 => _Clase.serie,
        _ => _Clase.extra,
      },
      fama: a['userCount'] as int? ?? 0,
      empieza: _dia(a['startDate']),
      cartel: (imagenes['small'] ?? imagenes['original']) as String?,
      episodios: a['episodeCount'] as int?,
      siguiente: _dia(a['nextRelease']),
    );
  }

  /// La hora viene en la de Japón: aquí puede ser todavía el día anterior.
  static DateTime? _dia(Object? texto) {
    final f = DateTime.tryParse(texto as String? ?? '');
    return f == null ? null : soloDia(f.toLocal());
  }

  int cercania(String buscado) => [
    principal,
    ...titulos,
  ].map((t) => parecido(buscado, t)).reduce((a, b) => a < b ? a : b);

  /// «Season 3 Part 2» es la mitad que faltaba de la «Season 3». [titulos] son
  /// los de esa, normalizados.
  bool esSegundaParteDe(Set<String> titulos) =>
      [principal, ...this.titulos].any((t) {
        final m = RegExp(
          r'^(.+?)\W*\b(?:(?:part|cour)\W*(?:[2-9]|ii+)|2nd (?:part|cour))\W*$',
          caseSensitive: false,
        ).firstMatch(t);
        return m != null && titulos.contains(normalizar(m.group(1)!));
      });

  /// Las que cambian de nombre en cada serie: «Dragon Ball GT» o «Baki Hanma»
  /// son animes aparte aunque continúen la misma historia.
  static const _sagas = {
    'dragonball',
    'baki',
    'mobilesuitgundam',
    'kidousenshigundam',
    'digimon',
    'macross',
    'lupin',
    'saintseiya',
    'lovelive',
  };

  static final _marca = RegExp(
    r'^\W*(?:(?:the|final|first|second|third|fourth|\d+(?:st|nd|rd|th)?)\W+)*'
    r'(?:season|part|cour|ii+|iv)?\W*\d*\W*$',
    caseSensitive: false,
  );

  /// Lo que queda de cada título al quitarle los de [primera].
  Iterable<String> _restos(_Ficha primera) sync* {
    for (final t in [principal, ...titulos]) {
      for (final p in [primera.principal, ...primera.titulos]) {
        if (t.toLowerCase().startsWith(p.toLowerCase())) {
          yield t.substring(p.length);
        }
      }
    }
  }

  /// «Baki: algo» y «Baki 2nd Season» sí son de «Baki».
  bool _mismoNombreQue(_Ficha primera) => _restos(primera).any(
    (r) =>
        r.startsWith(':') ||
        (_marca.hasMatch(r) &&
            r.contains(RegExp('[a-z]', caseSensitive: false))),
  );

  /// Cómo se llama esta temporada de [primera], si es algo más que un número.
  String? nombrePropio(_Ficha primera) =>
      _restos(primera).any(_marca.hasMatch) ? null : ingles ?? principal;

  /// Si se llama como [primera] y algo más. «Naruto Shippuden» también empieza
  /// igual, pero dos series tan largas no son temporadas la una de la otra.
  bool esTemporadaDe(_Ficha primera) {
    if ((episodios ?? 0) >= 100 && (primera.episodios ?? 0) >= 100) {
      return false;
    }
    if (_sagas.any(normalizar(primera.principal).contains)) {
      return _mismoNombreQue(primera);
    }
    final comienzos = {
      for (final t in [primera.principal, ...primera.titulos]) ...[
        normalizar(t),
        // «Kaguya-sama: algo» y «Kaguya-sama: otra cosa».
        if (t.contains(': ')) normalizar(t.split(': ').first),
      ],
    }..removeWhere((t) => t.isEmpty);
    return [
      principal,
      ...titulos,
    ].map(normalizar).any((t) => comienzos.any(t.startsWith));
  }
}
