import 'package:http/http.dart' as http;

import '../modelo/parecido.dart';
import 'manga_updates.dart' show variantes;
import 'red.dart';

/// Las portadas de cada tomo, de MangaDex. Piden que se les cite y no pasar de
/// cinco peticiones por segundo. De aquí solo salen portadas: ni capítulos ni
/// enlaces a ellos.
class MangaDex {
  MangaDex({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  void cerrar() => _cliente.close();

  /// Tomo -> dirección. La portada española, si la tienen; si no, la japonesa,
  /// que casi siempre lleva el mismo dibujo.
  Future<Map<int, String>> portadas(
    String titulo, {
    int? mangaUpdatesId,
  }) async {
    for (final t in variantes(titulo)) {
      final id = await _idDe(t, mangaUpdatesId);
      if (id != null) return _deTomos(id);
    }
    return const {};
  }

  Future<String?> _idDe(String titulo, int? mangaUpdatesId) async {
    final json = await _pedir('/manga', {
      'title': titulo,
      'limit': '10',
      'order[relevance]': 'desc',
    });
    String? porTitulo;
    for (final m in json['data'] as List? ?? const []) {
      if (m case {
        'id': final String id,
        'attributes': final Map<String, dynamic> a,
      }) {
        // La misma ficha de MangaUpdates: es ese seguro.
        final ficha = (a['links'] as Object?) is Map ? a['links']['mu'] : null;
        if (mangaUpdatesId != null &&
            (ficha == mangaUpdatesId.toRadixString(36) ||
                ficha == '$mangaUpdatesId')) {
          return id;
        }
        final nombres = [
          if (a['title'] case final Map t) ...t.values,
          for (final t in a['altTitles'] as List? ?? const [])
            if (t is Map) ...t.values,
        ];
        if (porTitulo == null &&
            // Si las dos dicen su ficha y no es la misma, es otra obra.
            (mangaUpdatesId == null || ficha == null) &&
            nombres.any((n) => n is String && parecido(titulo, n) == 0)) {
          porTitulo = id;
        }
      }
    }
    return porTitulo;
  }

  Future<Map<int, String>> _deTomos(String id) async {
    const idiomas = ['es', 'es-la', 'ja'];
    final mejores = <int, (int, String)>{};
    for (var desde = 0; desde < 300; desde += 100) {
      final json = await _pedir('/cover', {
        'manga[]': id,
        'limit': '100',
        'offset': '$desde',
        'order[volume]': 'asc',
        'locales[]': idiomas,
      });
      for (final c in json['data'] as List? ?? const []) {
        if (c case {
          'attributes': {
            'volume': final String tomo,
            'fileName': final String archivo,
            'locale': final String idioma,
          },
        }) {
          final n = int.tryParse(tomo);
          final orden = idiomas.indexOf(idioma);
          if (n == null || orden < 0) continue;
          if ((mejores[n]?.$1 ?? 9) <= orden) continue;
          mejores[n] = (
            orden,
            'https://uploads.mangadex.org/covers/$id/$archivo.512.jpg',
          );
        }
      }
      final total = json['total'];
      if (total is! int || desde + 100 >= total) break;
    }
    return {
      for (final MapEntry(key: n, value: (_, url)) in mejores.entries) n: url,
    };
  }

  Future<Map<String, dynamic>> _pedir(
    String ruta,
    Map<String, Object> datos,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return pedirJson(
      _cliente,
      Uri.https('api.mangadex.org', ruta, datos),
      fuente: 'MangaDex',
    );
  }
}

/// Los tomos de un kanzenban o de una edición coleccionista no son los
/// japoneses de siempre: sus portadas no valdrían.
bool otraEdicion(String titulo) => RegExp(
  r'edici[oó]n|edition|kanzenban|maximum|deluxe|bestseller|integral|\d\s*en\s*\d',
  caseSensitive: false,
).hasMatch(titulo);
