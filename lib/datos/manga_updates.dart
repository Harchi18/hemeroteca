import 'package:http/http.dart' as http;

import '../modelo/parecido.dart';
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
  final int? anio;
  final int? publicados;
  final int votos;

  /// Para que la carátula viaje de la lista a la pantalla siguiente.
  String get vuelo => 'busca-$id-$titulo-$editorial';
}

/// La búsqueda de MangaUpdates. No pide clave, solo decir quién pregunta,
/// citarla y no ir deprisa.
class MangaUpdates {
  MangaUpdates({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  static const _noSonManga = {'Novel', 'Doujinshi', 'Artbook', 'Drama CD'};

  void cerrar() => _cliente.close();

  static Uri pagina(int id) =>
      Uri.https('www.mangaupdates.com', '/series/${id.toRadixString(36)}');

  Future<List<MangaEncontrado>> buscar(String texto) async {
    final directos = await _buscar(texto);
    final buenos = [
      for (final m in directos)
        if (parecido(texto, m.titulo) < 3) m,
    ];
    // Si alguno se llama así, los que solo se parecen estorban.
    if (buenos.isNotEmpty) return buenos;
    final List<Traduccion> traducciones;
    try {
      traducciones = await traducir(texto, _cliente);
    } on ErrorBusqueda {
      return directos;
    }
    final encontrados = <int, MangaEncontrado>{};
    for (final t in traducciones.take(3)) {
      for (final m in await _buscar(t.original)) {
        if (t.nombres.any(
          (n) => parecido(n, m.titulo) == 0 || parecido(n, m.original) == 0,
        )) {
          encontrados.putIfAbsent(
            m.id!,
            () => MangaEncontrado(
              id: m.id,
              titulo: t.espanol,
              original: m.titulo,
              cartel: m.cartel,
              anio: m.anio,
              votos: m.votos,
            ),
          );
        }
      }
    }
    return encontrados.isEmpty ? directos : [...encontrados.values];
  }

  Future<List<MangaEncontrado>> _buscar(String texto) async {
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
        final titulo = mejorTitulo(texto, principal, [
          _limpio(r['hit_title']),
        ]);
        final imagen = f['image'];
        final url = imagen is Map ? imagen['url'] : null;
        lista.add(
          MangaEncontrado(
            id: id,
            titulo: titulo,
            original: titulo == principal ? '' : principal,
            cartel: url is Map ? url['original'] as String? : null,
            anio: int.tryParse('${f['year']}'),
            votos: f['rating_votes'] as int? ?? 0,
          ),
        );
      }
    }
    return ordenar(texto, lista, titulo: (m) => m.titulo, fama: (m) => m.votos);
  }

  /// El manga que se llama exactamente así, o null.
  Future<MangaEncontrado?> exacto(String titulo) async {
    for (final t in variantes(titulo)) {
      final primero = (await buscar(t)).firstOrNull;
      if (primero != null && parecido(t, primero.titulo) == 0) return primero;
      await Future<void>.delayed(const Duration(milliseconds: 600));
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
  List<MangaEncontrado> web,
) {
  final sobran = [...web];
  final juntos = <MangaEncontrado>[];
  for (final f in fichas) {
    final suTitulo = normalizar(f.titulo);
    final i = sobran.indexWhere(
      (m) =>
          normalizar(m.titulo) == suTitulo ||
          normalizar(m.original) == suTitulo,
    );
    if (i < 0 && parecido(texto, f.titulo) == 3) continue;
    final m = i < 0 ? null : sobran.removeAt(i);
    juntos.add(
      MangaEncontrado(
        id: m?.id,
        titulo: f.titulo,
        original: m != null && normalizar(m.titulo) != suTitulo ? m.titulo : '',
        editorial: f.editorial,
        cartel: m?.cartel,
        anio: m?.anio,
        publicados: f.publicados,
        // En España se publica seguro: por delante de sus tocayos.
        votos: 1 << 30,
      ),
    );
  }
  return ordenar(
    texto,
    [...juntos, ...sobran],
    titulo: (m) => m.titulo,
    fama: (m) => m.votos,
  );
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
