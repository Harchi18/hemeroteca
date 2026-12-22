import 'dart:convert';

import 'package:http/http.dart' as http;

import '../modelo/anime.dart';
import '../modelo/fechas.dart';

class ErrorTmdb implements Exception {
  const ErrorTmdb(this.mensaje, {this.sinRed = false});

  final bool sinRed;

  /// Listo para enseñarlo en pantalla.
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Lo justo de la API de TMDB: buscar anime y consultar su ficha.
///
/// Este producto usa la API de TMDB, pero no está avalado ni certificado por
/// TMDB. La clave la pone cada usuario en Ajustes y nunca sale de su móvil.
class Tmdb {
  Tmdb(this.clave, {http.Client? cliente})
    : _cliente = cliente ?? http.Client();

  final String clave;
  final http.Client _cliente;

  static const _animacion = 16;

  static String urlCartel(String ruta) =>
      'https://image.tmdb.org/t/p/w185$ruta';

  void cerrar() => _cliente.close();

  /// TMDB da dos credenciales: una clave corta (v3) y un token largo (v4).
  Future<Map<String, dynamic>> _pedir(
    String ruta, [
    Map<String, String> parametros = const {},
  ]) async {
    final corta = RegExp(r'^[0-9a-f]{32}$').hasMatch(clave);
    final uri = Uri.https('api.themoviedb.org', '/3/$ruta', {
      'language': 'es-ES',
      ...parametros,
      if (corta) 'api_key': clave,
    });
    final http.Response r;
    try {
      r = await _cliente
          .get(uri, headers: {if (!corta) 'Authorization': 'Bearer $clave'})
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw const ErrorTmdb('No hay conexión con TMDB', sinRed: true);
    }
    if (r.statusCode == 401) {
      throw const ErrorTmdb('TMDB no acepta la clave. Revísala en Ajustes.');
    }
    if (r.statusCode != 200) {
      throw ErrorTmdb('TMDB ha respondido con un error (${r.statusCode})');
    }
    return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  }

  /// Solo animación japonesa, que es de lo que va esto.
  Future<List<Anime>> buscar(String texto) async {
    final json = await _pedir('search/multi', {'query': texto});
    return [
      for (final r in (json['results'] as List).cast<Map<String, dynamic>>())
        if ((r['media_type'] == 'tv' || r['media_type'] == 'movie') &&
            r['original_language'] == 'ja' &&
            (r['genre_ids'] as List? ?? const []).contains(_animacion))
          _basico(r, r['media_type'] == 'movie'),
    ];
  }

  static Anime _basico(Map<String, dynamic> r, bool peli) => Anime(
    id: '',
    tmdbId: r['id'] as int,
    titulo: (peli ? r['title'] : r['name']) as String,
    tipo: peli ? TipoAnime.peli : TipoAnime.serie,
    anio: _fecha(peli ? r['release_date'] : r['first_air_date'])?.year,
    cartel: r['poster_path'] as String?,
  );

  /// Devuelve [a] con los datos de TMDB al día y sin tocar lo del usuario.
  Future<Anime> completar(Anime a) async {
    final id = a.tmdbId;
    if (id == null) return a;
    if (a.tipo == TipoAnime.peli) {
      final j = await _pedir('movie/$id');
      final sale = _fecha(j['release_date']);
      return a.copia(
        anio: () => sale?.year ?? a.anio,
        cartel: () => j['poster_path'] as String? ?? a.cartel,
        estreno: () =>
            sale == null ? null : Estreno(fecha: sale, etiqueta: 'Estreno'),
      );
    }
    final j = await _pedir('tv/$id');
    final siguiente = j['next_episode_to_air'] as Map<String, dynamic>?;
    final fecha = _fecha(siguiente?['air_date']);
    return a.copia(
      episodios: () => j['number_of_episodes'] as int? ?? a.episodios,
      anio: () => _fecha(j['first_air_date'])?.year ?? a.anio,
      cartel: () => j['poster_path'] as String? ?? a.cartel,
      estreno: () => fecha == null
          ? null
          : Estreno(
              fecha: fecha,
              etiqueta:
                  'T${siguiente!['season_number']} E${siguiente['episode_number']}',
            ),
    );
  }

  static DateTime? _fecha(Object? texto) {
    final f = DateTime.tryParse(texto as String? ?? '');
    return f == null ? null : soloDia(f);
  }
}
