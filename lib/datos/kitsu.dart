import 'package:http/http.dart' as http;

import '../modelo/anime.dart';
import '../modelo/fechas.dart';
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
      'episodeCount,subtype,nextRelease,userCount';

  @override
  void cerrar() => _cliente.close();

  Future<Map<String, dynamic>> _pedir(
    String ruta, [
    Map<String, String> parametros = const {},
  ]) => pedirJson(
    _cliente,
    Uri.https('kitsu.io', '/api/edge/$ruta', {
      'fields[anime]': _campos,
      ...parametros,
    }),
    fuente: 'Kitsu',
    cabeceras: const {'Accept': 'application/vnd.api+json'},
  );

  @override
  Future<List<Anime>> buscar(String texto) async {
    final directos = await _buscar(texto);
    final buenos = [
      for (final f in directos)
        if (f.cercania(texto) < 3) f.anime(texto),
    ];
    // Si alguno se llama así, los que solo se parecen estorban.
    if (buenos.isNotEmpty) return buenos;
    // Nadie se llama así: puede ser el título español.
    final List<Traduccion> traducciones;
    try {
      traducciones = await traducir(texto, _cliente);
    } on ErrorBusqueda {
      return [for (final f in directos) f.anime(texto)];
    }
    final encontrados = <int, Anime>{};
    for (final t in traducciones.take(3)) {
      for (final f in await _buscar(t.original)) {
        if (t.nombres.any((n) => f.cercania(n) == 0)) {
          encontrados.putIfAbsent(
            f.id,
            () => f.anime(texto).copia(titulo: t.espanol),
          );
        }
      }
    }
    if (encontrados.isNotEmpty) return [...encontrados.values];
    return [for (final f in directos) f.anime(texto)];
  }

  Future<List<_Ficha>> _buscar(String texto) async {
    final json = await _pedir('anime', {
      'filter[text]': texto,
      'page[limit]': '20',
    });
    final fichas = [
      for (final r in json['data'] as List? ?? const [])
        ?_Ficha.leer(r as Map<String, dynamic>),
    ];
    return ordenar(
      texto,
      fichas,
      titulo: (f) => mejorTitulo(texto, f.principal, f.titulos),
      fama: (f) => f.fama,
    );
  }

  @override
  Future<Anime> completar(Anime a) async {
    final id = a.kitsuId;
    if (id == null) return a;
    final json = await _pedir('anime/$id');
    final f = _Ficha.leer(json['data'] as Map<String, dynamic>);
    if (f == null) return a;
    return a.copia(
      episodios: () => f.episodios ?? a.episodios,
      anio: () => f.empieza?.year ?? a.anio,
      cartel: () => f.cartel ?? a.cartel,
      estreno: () => f.estreno,
    );
  }

  /// Mangas, para cuando MangaUpdates no tiene la carátula.
  Future<List<MangaEncontrado>> mangas(String texto) async {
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
    return ordenar(
      texto,
      [
        for (final r in json['data'] as List? ?? const [])
          if (_Ficha.leer(r as Map<String, dynamic>) case final f?
              when !const {
                'novel',
                'doujin',
              }.contains((r['attributes'] as Map)['subtype']))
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
  }
}

class _Ficha {
  const _Ficha({
    required this.id,
    required this.principal,
    required this.titulos,
    required this.tipo,
    required this.fama,
    this.empieza,
    this.cartel,
    this.episodios,
    this.siguiente,
  });

  final int id;
  final String principal;
  final List<String> titulos;
  final TipoAnime tipo;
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
      tipo: a['subtype'] == 'movie' ? TipoAnime.peli : TipoAnime.serie,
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

  Estreno? get estreno => switch (tipo) {
    TipoAnime.peli =>
      empieza == null ? null : Estreno(fecha: empieza!, etiqueta: 'Estreno'),
    TipoAnime.serie =>
      siguiente == null
          ? null
          : Estreno(fecha: siguiente!, etiqueta: 'Episodio nuevo'),
  };

  Anime anime(String buscado) => Anime(
    id: '',
    kitsuId: id,
    titulo: mejorTitulo(buscado, principal, titulos),
    tipo: tipo,
    anio: empieza?.year,
    cartel: cartel,
    episodios: tipo == TipoAnime.peli ? null : episodios,
    estreno: estreno,
  );
}
