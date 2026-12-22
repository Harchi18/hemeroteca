import 'dart:convert';

import 'package:http/http.dart' as http;

import '../modelo/serie.dart';
import 'catalogo.dart';

/// Lo que se ha podido averiguar de un código desconocido.
class Pista {
  const Pista({required this.titulo, this.serie, this.tomo});
  final String titulo;
  final Serie? serie;
  final int? tomo;
}

/// Pregunta a Google Books qué libro es. Es solo una ayuda: el usuario
/// confirma siempre.
Future<Pista?> buscarLibro(
  String isbn,
  List<Serie> series, {
  http.Client? cliente,
}) async {
  final c = cliente ?? http.Client();
  try {
    final r = await c
        .get(
          Uri.https('www.googleapis.com', '/books/v1/volumes', {
            'q': 'isbn:$isbn',
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) return null;
    final json = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final libros = json['items'] as List? ?? const [];
    if (libros.isEmpty) return null;
    final info = (libros.first as Map)['volumeInfo'] as Map;
    final titulo = [
      info['title'],
      info['subtitle'],
    ].nonNulls.join(' ').trim();
    return titulo.isEmpty ? null : interpretar(titulo, series);
  } catch (_) {
    return null;
  } finally {
    if (cliente == null) c.close();
  }
}

/// Saca serie y tomo de títulos como «Blue Lock nº 32» o «Eyeshield 21 nº 11/13».
Pista interpretar(String titulo, List<Serie> series) {
  final limpio = normalizar(titulo);
  Serie? serie;
  for (final s in series) {
    final t = normalizar(s.titulo);
    // La más larga: «Blue Lock Episode Nagi» antes que «Blue Lock».
    if (t.isNotEmpty &&
        limpio.startsWith(t) &&
        t.length > normalizar(serie?.titulo ?? '').length) {
      serie = s;
    }
  }
  final numero = RegExp(
    r'(?:^|\D)0*(\d{1,3})(?:\s*(?:/|de)\s*\d{1,3})?\s*\)?$',
  ).firstMatch(titulo.trim());
  var tomo = numero == null ? null : int.parse(numero.group(1)!);
  // «Eyeshield 21» a secas no es el tomo 21.
  if (serie != null && limpio == normalizar(serie.titulo)) tomo = null;
  return Pista(titulo: titulo, serie: serie, tomo: tomo);
}
