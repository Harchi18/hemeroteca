import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/fusion.dart' show mismaEditorial, normalizar;
import '../modelo/portada_isbn.dart';
import '../modelo/serie.dart';

export '../modelo/fusion.dart' show normalizar;

/// Fechas de salida mantenidas en `catalogo/catalogo.json` de este repositorio.
class Catalogo {
  const Catalogo(this.fichas, {this.actualizado = ''});

  static final direccion = Uri.parse(
    'https://raw.githubusercontent.com/Harchi18/hemeroteca/main/catalogo/catalogo.json',
  );
  static const _clave = 'catalogo';

  final List<FichaCatalogo> fichas;

  /// Fecha ISO, así que se puede comparar como texto.
  final String actualizado;

  factory Catalogo.desdeTexto(String texto) {
    final json = jsonDecode(texto) as Map<String, dynamic>;
    return Catalogo([
      for (final s in json['series'] as List)
        FichaCatalogo.desdeJson(s as Map<String, dynamic>),
    ], actualizado: json['actualizado'] as String? ?? '');
  }

  static Catalogo? _intentar(String? texto) {
    if (texto == null) return null;
    try {
      return Catalogo.desdeTexto(texto);
    } catch (_) {
      return null;
    }
  }

  /// El que ya está en el móvil: el último descargado o el que trae la app, el
  /// que sea más nuevo. Sin esto, abrir sin cobertura daría fechas viejas.
  static Future<Catalogo> local(
    SharedPreferences prefs, {
    AssetBundle? recursos,
  }) async {
    final incluido = _intentar(
      await (recursos ?? rootBundle).loadString('catalogo/catalogo.json'),
    );
    final guardado = _intentar(prefs.getString(_clave));
    return _masNuevo(guardado, incluido) ?? const Catalogo([]);
  }

  /// Descarga el de GitHub y lo guarda. Devuelve null si no hay red, si llega
  /// roto o si es más viejo que [actual].
  static Future<Catalogo?> descargar(
    SharedPreferences prefs,
    Catalogo actual, {
    http.Client? cliente,
  }) async {
    final c = cliente ?? http.Client();
    try {
      final r = await c.get(direccion).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final texto = utf8.decode(r.bodyBytes);
      final nuevo = _intentar(texto);
      if (nuevo == null ||
          nuevo.actualizado.compareTo(actual.actualizado) < 0) {
        return null;
      }
      await prefs.setString(_clave, texto);
      return nuevo;
    } catch (_) {
      return null; // Sin red: se sigue con el que hay.
    } finally {
      if (cliente == null) c.close();
    }
  }

  static Catalogo? _masNuevo(Catalogo? a, Catalogo? b) {
    if (a == null || b == null) return a ?? b;
    return a.actualizado.compareTo(b.actualizado) >= 0 ? a : b;
  }

  Serie aplicar(Serie serie) => fichaDe(serie)?.aplicar(serie) ?? serie;

  FichaCatalogo? fichaDe(Serie serie) =>
      fichas.where((f) => f.es(serie)).firstOrNull;

  /// De quién es un código, si se sabe.
  FichaCatalogo? conIsbn(String isbn) =>
      fichas.where((f) => f.codigos.containsKey(isbn)).firstOrNull;
}

class FichaCatalogo {
  const FichaCatalogo({
    required this.titulo,
    required this.editorial,
    this.publicados,
    this.total,
    this.lanzamientos = const [],
    this.isbns = const {},
    this.alias = const [],
  });

  final String titulo;

  /// Otros nombres de lo mismo: «Kimetsu no Yaiba».
  final List<String> alias;
  final String editorial;
  final int? publicados;
  final int? total;
  final List<Lanzamiento> lanzamientos;

  /// Código de barras -> tomo.
  final Map<String, int> isbns;

  /// Código -> tomo, de todas partes.
  Map<String, int> get codigos => {
    ...isbns,
    for (final l in lanzamientos) ?l.isbn: l.tomo,
  };

  /// Las portadas españolas de los tomos de los que se sabe el código. Si hay
  /// dos, la del primero.
  Map<int, String> get portadas => {
    for (final MapEntry(key: isbn, value: tomo)
        in codigos.entries.toList().reversed)
      tomo: ?portadaIsbn(isbn),
  };

  String? get portada => portadas[1];

  factory FichaCatalogo.desdeJson(Map<String, dynamic> j) => FichaCatalogo(
    titulo: j['titulo'] as String,
    alias: [...(j['alias'] as List? ?? const []).cast<String>()],
    editorial: j['editorial'] as String,
    publicados: j['publicados'] as int?,
    total: j['total'] as int?,
    lanzamientos: [
      for (final l in j['lanzamientos'] as List? ?? [])
        Lanzamiento.desdeJson(l as Map<String, dynamic>),
    ],
    isbns: {
      // Un tomo reimpreso puede llevar otro código.
      for (final e in (j['isbns'] as Map<String, dynamic>? ?? {}).entries)
        for (final isbn in e.value as List) isbn as String: int.parse(e.key),
    },
  );

  bool es(Serie s) =>
      seLlama(s.titulo) && mismaEditorial(s.editorial, editorial);

  bool seLlama(String otro) {
    final n = normalizar(otro);
    return normalizar(titulo) == n || alias.any((a) => normalizar(a) == n);
  }

  /// Los que ya están en las tiendas, contando lo que ha salido desde que se
  /// escribió el catálogo.
  int? publicadosA(DateTime hoy) => lanzamientos
      .where((l) => l.haSalido(hoy))
      .map((l) => l.tomo)
      .fold(publicados, _mayor);

  Serie aplicar(Serie s) {
    final manuales = s.lanzamientos.where((l) => l.manual).toList();
    final mios = {for (final l in manuales) l.tomo};
    return s.copia(
      publicados: () => publicados ?? s.publicados,
      total: () => total ?? s.total,
      isbnsCatalogo: isbns,
      lanzamientos: [
        ...manuales,
        for (final l in lanzamientos)
          if (!mios.contains(l.tomo)) l,
      ],
    );
  }
}

int? _mayor(int? a, int b) => a == null || b > a ? b : a;
