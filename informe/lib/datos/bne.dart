import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../modelo/fusion.dart' show normalizar;
import '../modelo/tomos.dart';
import 'red.dart';

/// Una edición española según la Biblioteca Nacional. Un registro puede traer
/// todos los tomos de la serie o solo uno.
class EdicionBne {
  const EdicionBne({
    required this.titulo,
    required this.editorial,
    required this.codigos,
    this.anio,
    this.esComic = false,
  });

  /// Sin el número de tomo.
  final String titulo;
  final String editorial;

  /// ISBN sin guiones -> tomo, o null si no lo dice.
  final Map<String, int?> codigos;
  final int? anio;
  final bool esComic;
}

/// El catálogo de la Biblioteca Nacional de España: por el depósito legal,
/// ahí está casi todo lo que se publica aquí, con el ISBN de cada tomo. Lo
/// ofrece para consultarlo desde programas (protocolo SRU).
class BibliotecaNacional {
  BibliotecaNacional({http.Client? cliente})
    : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  void cerrar() => _cliente.close();

  Future<EdicionBne?> porIsbn(String isbn) async =>
      (await _buscar('alma.isbn=$isbn')).firstOrNull;

  /// Cómics cuyo título lleva todas las palabras de [titulo].
  Future<List<EdicionBne>> porTitulo(String titulo) async {
    // Las comillas cerrarían la consulta.
    final limpio = titulo.replaceAll(RegExp(r'["\\=<>()/]'), ' ').trim();
    if (limpio.isEmpty) return const [];
    return [
      for (final e in await _buscar('alma.title="$limpio"'))
        if (e.esComic) e,
    ];
  }

  Future<List<EdicionBne>> _buscar(String consulta) async {
    final texto = await pedirTexto(
      _cliente,
      Uri.https('catalogo.bne.es', '/view/sru/34BNE_INST', {
        'version': '1.2',
        'operation': 'searchRetrieve',
        'recordSchema': 'marcxml',
        'maximumRecords': '30',
        'query': consulta,
      }),
      fuente: 'Biblioteca Nacional',
    );
    final XmlDocument xml;
    try {
      xml = XmlDocument.parse(texto);
    } on XmlException {
      throw const ErrorBusqueda(
        'La Biblioteca Nacional ha respondido algo que no entiendo',
      );
    }
    return [
      for (final r in xml.findAllElements('recordData', namespace: '*'))
        ?_leer(r),
    ];
  }

  static final _editoriales = RegExp(
    r'norma|planeta|ivrea|panini|milky ?way|distrito manga|\becc\b|arechi|'
    r'fandogamia|kitsune|ooso|kodai|moztros|gl[eé]nat|mangaline|tomodomo|'
    r'satori|sekai|hidra|letrablanka|edt|babylon|now evolution',
    caseSensitive: false,
  );

  static EdicionBne? _leer(XmlElement registro) {
    List<String> campo(String tag, String codigos) => [
      for (final d in registro.findAllElements('datafield', namespace: '*'))
        if (d.getAttribute('tag') == tag)
          [
            for (final s in d.findElements('subfield', namespace: '*'))
              if (codigos.contains(s.getAttribute('code') ?? '-')) s.innerText,
          ].join(' ').trim(),
    ];

    final principal = campo('245', 'anp').firstOrNull;
    if (principal == null) return null;
    final (corto, suTomo) = separarTomo(principal);
    if (corto.isEmpty) return null;
    // El subtítulo distingue series: «Boruto» y «Boruto: Two Blue Vortex».
    final (subtitulo, otroTomo) = separarTomo(
      campo('245', 'b').firstOrNull ?? '',
    );
    final titulo = subtitulo.isEmpty ? corto : '$corto: $subtitulo';
    final codigos = <String, int?>{};
    for (final c in campo('020', 'aq')) {
      final isbn = RegExp(r'97[89][\d -]{10,14}').firstMatch(c)?.group(0);
      if (isbn == null) continue;
      final cifras = isbn.replaceAll(RegExp('[^0-9]'), '');
      if (cifras.length != 13) continue;
      final v = RegExp(
        r'(?:v|vol|t|n[.ºo°]*)\.?\s*0*(\d{1,3})\b',
        caseSensitive: false,
      ).firstMatch(c.substring(c.indexOf(isbn) + isbn.length));
      codigos[cifras] = v == null
          ? suTomo ?? otroTomo
          : _valido(int.parse(v.group(1)!));
    }
    final publicacion = [...campo('264', 'b'), ...campo('260', 'b')];
    final editorial = (publicacion.firstOrNull ?? '').replaceAll(
      RegExp(r'[\s,;:/]+$'),
      '',
    );
    final generos = [...campo('655', 'a'), ...campo('650', 'a')].join(' ');
    final anio = RegExp(r'(19|20)\d\d')
        .firstMatch([...campo('264', 'c'), ...campo('260', 'c')].join(' '));
    return EdicionBne(
      titulo: titulo,
      editorial: editorial,
      codigos: codigos,
      anio: anio == null ? null : int.parse(anio.group(0)!),
      esComic:
          RegExp('manga|c[oó]mic', caseSensitive: false).hasMatch(generos) ||
          _editoriales.hasMatch(editorial),
    );
  }

  static int? _valido(int n) => n <= maximoTomo ? n : null;
}

/// «Kiyoshi, el exorcista volumen 2» → («Kiyoshi, el exorcista», 2).
(String, int?) separarTomo(String texto) {
  final limpio = texto
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[\s/:;,.=]+$'), '')
      .trim();
  final m = RegExp(
    r'^(.*?)[\s,.:(]+(?:volumen|vol|tomo|n[úu]m(?:ero)?|n[ºo°]|v|t)\.?\s*'
    r'0*(\d{1,3})(?:\s*(?:/|de)\s*\d{1,3})?\)?$',
    caseSensitive: false,
  ).firstMatch(limpio);
  if (m == null) return (limpio, null);
  return (
    m.group(1)!.replaceAll(RegExp(r'[\s/:;,.=]+$'), ''),
    int.parse(m.group(2)!),
  );
}

/// Los códigos de barras de una serie, de todas las ediciones que se llaman
/// igual y son de su editorial. Si no se sabe cuál es, solo si no hay duda.
Map<String, int> codigosDe(
  Iterable<EdicionBne> ediciones, {
  required String titulo,
  required String editorial,
  required bool tomoUnico,
}) {
  final suyas = [
    for (final e in ediciones)
      if (normalizar(e.titulo) == normalizar(titulo) &&
          (editorial.isEmpty || mismaCasa(e.editorial, editorial)))
        e,
  ];
  if (suyas.any((e) => !mismaCasa(e.editorial, suyas.first.editorial))) {
    return const {};
  }
  return {
    for (final e in suyas)
      for (final MapEntry(key: isbn, value: tomo) in e.codigos.entries)
        isbn: ?(tomo ?? (tomoUnico ? 1 : null)),
  };
}

/// «Planeta DeAgostini» y «Planeta Cómic», «Norma» y «Norma Editorial».
bool mismaCasa(String a, String b) {
  String primera(String t) => normalizar(t.trim().split(' ').first);
  return primera(a).isNotEmpty && primera(a) == primera(b);
}
