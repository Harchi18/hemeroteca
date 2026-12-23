import 'package:http/http.dart' as http;

import '../modelo/parecido.dart';
import '../modelo/portada_isbn.dart';
import 'bne.dart';
import 'catalogo.dart';
import 'red.dart';
import 'wikidata.dart';

/// Un manga encontrado al buscar, todavía sin añadir.
class MangaEncontrado {
  const MangaEncontrado({
    required this.titulo,
    this.id,
    this.original = '',
    this.editorial = '',
    this.cartel,
    this.miniatura,
    this.portadas = const {},
    this.anio,
    this.publicados,
    this.votos = 0,
  });

  /// El de MangaUpdates. Null si solo está en el catálogo de fechas.
  final int? id;
  final String titulo;

  /// El título principal, si no es el que se ha buscado.
  final String original;
  final String editorial;
  final String? cartel;

  /// La misma carátula en pequeño, para las listas.
  final String? miniatura;

  /// Las de los tomos españoles de los que se sabe el código.
  final Map<int, String> portadas;
  String? get portada => portadas[1];
  final int? anio;
  final int? publicados;
  final int votos;

  MangaEncontrado con({
    required String titulo,
    required String original,
    String? editorial,
    int? publicados,
    int? votos,
    Map<int, String>? portadas,
    String? cartel,
  }) => MangaEncontrado(
    id: id,
    titulo: titulo,
    original: original,
    editorial: editorial ?? this.editorial,
    cartel: cartel ?? this.cartel,
    miniatura: cartel == null ? miniatura : null,
    portadas: portadas ?? this.portadas,
    anio: anio,
    publicados: publicados ?? this.publicados,
    votos: votos ?? this.votos,
  );

  /// Para que la carátula viaje de la lista a la pantalla siguiente.
  String get vuelo =>
      'busca-$id-$titulo-$editorial-${id == null ? cartel : ''}';
}

/// La búsqueda de MangaUpdates. No pide clave, solo decir quién pregunta,
/// citarla y no ir deprisa.
class MangaUpdates {
  MangaUpdates({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  static const _noSonManga = {'Novel', 'Artbook', 'Drama CD'};

  /// Piden no pasar de dos por segundo, contando todo lo que haga la app.
  static const _hueco = Duration(milliseconds: 550);
  static DateTime _libre = DateTime(0);

  static Future<void> _esperarTurno() async {
    final ahora = DateTime.now();
    final mio = _libre.isAfter(ahora) ? _libre : ahora;
    _libre = mio.add(_hueco);
    if (mio.isAfter(ahora)) await Future<void>.delayed(mio.difference(ahora));
  }

  void cerrar() => _cliente.close();

  static Uri pagina(int id) =>
      Uri.https('www.mangaupdates.com', '/series/${id.toRadixString(36)}');

  /// Con [estricto], si no se puede preguntar por el título español, falla en
  /// vez de conformarse con lo que haya.
  Future<List<MangaEncontrado>> buscar(
    String texto, {
    bool estricto = false,
  }) async {
    final directos = await _buscar(texto);
    final buenos = _parecidos(texto, directos);
    // Si alguno se llama así, los que solo se parecen estorban.
    if (buenos.isNotEmpty) return buenos;
    final encontrados = <int, MangaEncontrado>{};
    try {
      for (final t in (await traducir(texto, _cliente)).take(3)) {
        for (final m in await _buscar(t.original)) {
          if (t.nombres.any(
            (n) => parecido(n, m.titulo) == 0 || parecido(n, m.original) == 0,
          )) {
            encontrados.putIfAbsent(
              m.id!,
              () => m.con(titulo: t.espanol, original: m.titulo),
            );
          }
        }
      }
    } on ErrorBusqueda {
      if (estricto) rethrow;
    }
    if (encontrados.isNotEmpty) return [...encontrados.values];
    if (estricto) return directos;
    // Último intento: la primera palabra larga suele ser un nombre propio.
    // «Kiyoshi el exorcista» es «Kiyoshi the Exorcist».
    final palabras = texto.split(RegExp(r'\s+'));
    final clave = palabras.where((p) => normalizar(p).length > 3).firstOrNull;
    if (clave == null || palabras.length < 2) return directos;
    return [
      ..._parecidos(clave, await _buscar(clave)).take(5),
      for (final m in directos)
        if (parecido(clave, m.titulo) == 3) m,
    ];
  }

  /// Cuántos tomos tiene una serie ya terminada en Japón; null si sigue o no
  /// se sabe.
  Future<int?> tomosEnTotal(int id) async {
    await _esperarTurno();
    final f = await pedirJson(
      _cliente,
      Uri.https('api.mangaupdates.com', '/v1/series/$id'),
      fuente: 'MangaUpdates',
    );
    final estado = f['status'];
    if (f['completed'] != true || estado is! String) return null;
    final m = RegExp(
      r'(\d+)\s+Volumes?',
      caseSensitive: false,
    ).firstMatch(estado);
    if (m != null) return int.parse(m.group(1)!);
    return estado.toLowerCase().contains('oneshot') ? 1 : null;
  }

  Future<List<MangaEncontrado>> _buscar(String texto) async {
    await _esperarTurno();
    final json = await pedirJson(
      _cliente,
      Uri.https('api.mangaupdates.com', '/v1/series/search'),
      fuente: 'MangaUpdates',
      cuerpo: {
        'search': texto,
        'perpage': 25,
        'exclude_genre': ['Hentai', 'Doujinshi'],
      },
    );
    final lista = <MangaEncontrado>[];
    for (final r in json['results'] as List? ?? const []) {
      if (r case {'record': final Map<String, dynamic> f}) {
        if (_noSonManga.contains(f['type'])) continue;
        final id = f['series_id'];
        final principal = _limpio(f['title']);
        if (id is! int || principal.isEmpty) continue;
        final titulo = mejorTitulo(texto, principal, [_limpio(r['hit_title'])]);
        final imagen = f['image'];
        final url = imagen is Map ? imagen['url'] : null;
        lista.add(
          MangaEncontrado(
            id: id,
            titulo: titulo,
            original: titulo == principal ? '' : principal,
            cartel: _texto(url, 'original'),
            miniatura: _texto(url, 'thumb'),
            anio: int.tryParse('${f['year']}'),
            votos: switch (f['rating_votes']) {
              final int n => n,
              _ => 0,
            },
          ),
        );
      }
    }
    return ordenar(texto, lista, titulo: (m) => m.titulo, fama: (m) => m.votos);
  }

  /// El manga que se llama exactamente así, o null.
  Future<MangaEncontrado?> exacto(String titulo) async {
    for (final t in variantes(titulo)) {
      final primero = (await buscar(t, estricto: true)).firstOrNull;
      if (primero != null && parecido(t, primero.titulo) == 0) return primero;
    }
    return null;
  }
}

/// Las ediciones españolas añaden coletillas que la obra original no lleva:
/// «Maximum Berserk», «Ajin: Semihumano», «Akame Ga Kill! Edición…».
List<String> variantes(String titulo) {
  final sinEdicion = titulo
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(
        RegExp(
          r'\b(?:edici[oó]n\b.*|kanzenban|maximum|ultimate edition|'
          r'(?:final|perfect|deluxe) edition)',
          caseSensitive: false,
        ),
        ' ',
      );
  final corto = sinEdicion.split(RegExp(r':\s| [-–] ')).first;
  final vistas = <String>{};
  return [
    for (final t in [titulo, sinEdicion, corto])
      if (normalizar(t).isNotEmpty && vistas.add(normalizar(t)))
        t.replaceAll(RegExp(r'\s+'), ' ').trim(),
  ];
}

/// Junta el catálogo de fechas (sabe la editorial española) con lo encontrado
/// en la web (tiene la carátula).
List<MangaEncontrado> juntarConCatalogo(
  String texto,
  List<FichaCatalogo> fichas,
  List<MangaEncontrado> web, {
  DateTime? hoy,
}) {
  final sobran = [...web];
  final juntos = <MangaEncontrado>[];
  for (final f in fichas) {
    final i = sobran.indexWhere(
      (m) =>
          f.seLlama(m.titulo) ||
          (m.original.isNotEmpty && f.seLlama(m.original)),
    );
    if (i < 0 && [f.titulo, ...f.alias].every((t) => parecido(texto, t) == 3)) {
      continue;
    }
    final m = i < 0 ? null : sobran.removeAt(i);
    juntos.add(
      (m ?? const MangaEncontrado(titulo: '')).con(
        titulo: f.titulo,
        original: m != null && normalizar(m.titulo) != normalizar(f.titulo)
            ? m.titulo
            : i < 0 && parecido(texto, f.titulo) == 3
            ? mejorTitulo(texto, f.titulo, f.alias)
            : '',
        editorial: f.editorial,
        publicados: f.publicadosA(hoy ?? DateTime.now()),
        portadas: f.portadas,
        // En España se publica seguro: por delante de sus tocayos.
        votos: 1 << 30,
      ),
    );
  }
  final todos = [...juntos, ...sobran];
  // Si nadie se llama así, la web ya ha puesto delante lo más probable.
  if (_parecidos(texto, todos).isEmpty) return todos;
  return ordenar(
    texto,
    todos,
    // «Kimetsu no Yaiba» también encuentra «Guardianes de la noche».
    titulo: (m) => mejorTitulo(texto, m.titulo, [m.original]),
    fama: (m) => m.votos,
  );
}

String? _texto(Object? mapa, String campo) {
  final v = mapa is Map ? mapa[campo] : null;
  return v is String && v.isNotEmpty ? v : null;
}

/// Algunos títulos llegan con símbolos de HTML, con el autor detrás para
/// distinguirlos, «Look Back (FUJIMOTO Tatsuki)», o con el idioma.
String _limpio(Object? texto) => texto is! String
    ? ''
    : texto
          .replaceAll('&quot;', '"')
          .replaceAll(RegExp('&#0?39;'), "'")
          .replaceAll('&amp;', '&')
          .replaceFirst(
            RegExp(r"\s+\((?:[A-Z][A-Z'-]+(?: [^)]*)?|Spanish)\)$"),
            '',
          )
          .trim();

List<MangaEncontrado> _parecidos(String texto, List<MangaEncontrado> lista) => [
  for (final m in lista)
    if (parecido(texto, m.titulo) < 3 || parecido(texto, m.original) < 3) m,
];

/// Las ediciones de la Biblioteca Nacional que se parecen a lo buscado, una
/// por título y editorial: puede haber un registro por tomo.
List<MangaEncontrado> mangasDe(String texto, List<EdicionBne> ediciones) {
  final juntas = <String, MangaEncontrado>{};
  for (final e in ediciones) {
    if (parecido(texto, e.titulo) == 3) continue;
    final clave = normalizar('${e.titulo}${e.editorial}');
    final antes = juntas[clave];
    juntas[clave] = MangaEncontrado(
      titulo: e.titulo,
      editorial: e.editorial,
      anio: antes?.anio ?? e.anio,
      portadas: {
        ...?antes?.portadas,
        for (final MapEntry(key: isbn, value: tomo) in e.codigos.entries)
          ?tomo: ?portadaIsbn(isbn),
      },
    );
  }
  return [...juntas.values];
}
