import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../modelo/serie.dart';

/// Fechas de salida mantenidas en `catalogo/catalogo.json` de este repositorio.
class Catalogo {
  const Catalogo(this.fichas);

  static final direccion = Uri.parse(
    'https://raw.githubusercontent.com/Harchi18/hemeroteca/main/catalogo/catalogo.json',
  );

  final List<FichaCatalogo> fichas;

  factory Catalogo.desdeTexto(String texto) {
    final json = jsonDecode(texto) as Map<String, dynamic>;
    return Catalogo([
      for (final s in json['series'] as List)
        FichaCatalogo.desdeJson(s as Map<String, dynamic>),
    ]);
  }

  /// El publicado en GitHub o, si no se puede, el que viene dentro de la app.
  static Future<Catalogo> cargar({http.Client? cliente}) async {
    final c = cliente ?? http.Client();
    try {
      final r = await c.get(direccion).timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        return Catalogo.desdeTexto(utf8.decode(r.bodyBytes));
      }
    } catch (_) {
      // Sin red o con un catálogo roto se usa el incluido.
    } finally {
      if (cliente == null) c.close();
    }
    return Catalogo.desdeTexto(
      await rootBundle.loadString('catalogo/catalogo.json'),
    );
  }

  Serie aplicar(Serie serie) {
    for (final f in fichas) {
      if (f.es(serie)) return f.aplicar(serie);
    }
    return serie;
  }
}

class FichaCatalogo {
  const FichaCatalogo({
    required this.titulo,
    required this.editorial,
    this.publicados,
    this.total,
    this.lanzamientos = const [],
  });

  final String titulo;
  final String editorial;
  final int? publicados;
  final int? total;
  final List<Lanzamiento> lanzamientos;

  factory FichaCatalogo.desdeJson(Map<String, dynamic> j) => FichaCatalogo(
    titulo: j['titulo'] as String,
    editorial: j['editorial'] as String,
    publicados: j['publicados'] as int?,
    total: j['total'] as int?,
    lanzamientos: [
      for (final l in j['lanzamientos'] as List? ?? [])
        Lanzamiento.desdeJson(l as Map<String, dynamic>),
    ],
  );

  /// Si la serie no tiene editorial apuntada, basta con el título.
  bool es(Serie s) =>
      normalizar(s.titulo) == normalizar(titulo) &&
      (s.editorial.isEmpty || normalizar(s.editorial) == normalizar(editorial));

  Serie aplicar(Serie s) {
    final manuales = s.lanzamientos.where((l) => l.manual).toList();
    final mios = {for (final l in manuales) l.tomo};
    return s.copia(
      publicados: () => publicados ?? s.publicados,
      total: () => total ?? s.total,
      lanzamientos: [
        ...manuales,
        for (final l in lanzamientos)
          if (!mios.contains(l.tomo)) l,
      ],
    );
  }
}

String normalizar(String texto) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñç';
  const sin = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    final i = con.indexOf(c);
    b.write(i < 0 ? c : sin[i]);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
