import 'fechas.dart';

enum TipoAnime {
  serie('Serie'),
  peli('Peli');

  const TipoAnime(this.nombre);
  final String nombre;
}

enum EstadoAnime {
  viendo('Viendo'),
  pendiente('Pendiente'),
  vista('Vista'),
  dejada('Dejada');

  const EstadoAnime(this.nombre);
  final String nombre;
}

/// Lo próximo que sale: un episodio o el estreno de una peli.
class Estreno {
  const Estreno({required this.fecha, required this.etiqueta});

  final DateTime fecha;

  /// «T2 E5» o «Estreno».
  final String etiqueta;

  factory Estreno.desdeJson(Map<String, dynamic> j) => Estreno(
    fecha: soloDia(DateTime.parse(j['fecha'] as String)),
    etiqueta: j['etiqueta'] as String,
  );

  Map<String, dynamic> aJson() => {
    'fecha': fechaIso(fecha),
    'etiqueta': etiqueta,
  };
}

/// Una temporada de un anime. Las bases de datos parten algunas en dos fichas:
/// [ids] son todas las suyas.
class Temporada {
  const Temporada({
    this.episodios,
    this.anio,
    this.ids = const [],
    this.titulo,
  });

  /// Null si aún no se sabe cuántos serán.
  final int? episodios;
  final int? anio;
  final List<int> ids;

  /// Solo si tiene nombre propio: «Tokyo Ghoul:re».
  final String? titulo;

  factory Temporada.desdeJson(Map<String, dynamic> j) => Temporada(
    episodios: j['episodios'] as int?,
    anio: j['anio'] as int?,
    ids: [...(j['ids'] as List? ?? const []).cast<int>()],
    titulo: j['titulo'] as String?,
  );

  Map<String, dynamic> aJson() => {
    'episodios': episodios,
    'anio': anio,
    if (ids.isNotEmpty) 'ids': ids,
    if (titulo != null) 'titulo': titulo,
  };
}

class Anime {
  const Anime({
    required this.id,
    required this.titulo,
    this.tipo = TipoAnime.serie,
    this.estado = EstadoAnime.pendiente,
    this.vistos = 0,
    this.episodios,
    this.nota,
    this.anio,
    this.tmdbId,
    this.kitsuId,
    this.cartel,
    this.estreno,
    this.temporadas = const [],
  });

  final String id;
  final String titulo;
  final TipoAnime tipo;
  final EstadoAnime estado;

  /// Episodios vistos y totales. En las pelis no se usan.
  final int vistos;
  final int? episodios;

  /// De 1 a 10.
  final int? nota;
  final int? anio;
  final int? tmdbId;
  final int? kitsuId;

  /// Dirección del cartel. Las de TMDB son solo la ruta, sin el servidor.
  final String? cartel;
  final Estreno? estreno;

  /// En orden. [vistos] cuenta episodios desde la primera, sin reiniciar.
  final List<Temporada> temporadas;

  Set<int> get _fichas => {?kitsuId, for (final t in temporadas) ...t.ids};

  /// Cuántos episodios hay antes de la temporada [i].
  int antesDe(int i) =>
      temporadas.take(i).fold(0, (n, t) => n + (t.episodios ?? 0));

  /// Cuántos has visto de la temporada [i].
  int vistosDe(int i) {
    final n = vistos - antesDe(i);
    final suyos = temporadas[i].episodios;
    // De la última puede no saberse cuántos son.
    return n < 0 ? 0 : (suyos != null && n > suyos ? suyos : n);
  }

  /// En qué temporada y episodio cae el número [n], contando desde cero
  /// temporadas. «T2 E5» o, si solo hay una, «episodio 5».
  String episodio(int n) {
    if (temporadas.length < 2) return 'episodio $n';
    var i = 0;
    while (i < temporadas.length - 1 && n > antesDe(i + 1)) {
      i++;
    }
    return 'T${i + 1} E${n - antesDe(i)}';
  }

  /// La diste por vista, pero ha salido algo nuevo.
  int get nuevos =>
      estado == EstadoAnime.vista && episodios != null && vistos < episodios!
      ? episodios! - vistos
      : 0;

  /// Junta lo apuntado en [otra], que era una temporada de este.
  Anime recogiendo(Anime otra) {
    final i = temporadas.indexWhere((t) => t.ids.contains(otra.kitsuId));
    final suyos = otra.temporadas.isEmpty && i > 0
        // Quien ha visto parte de la tercera ha visto las dos primeras.
        ? (otra.vistos == 0 ? 0 : antesDe(i) + otra.vistos)
        : otra.vistos;
    final visto = suyos > vistos ? suyos : vistos;
    return copia(
      vistos: visto,
      nota: () => nota ?? otra.nota,
      estado:
          otra.estado == EstadoAnime.viendo ||
              (estado == EstadoAnime.pendiente && visto > 0)
          ? EstadoAnime.viendo
          : null,
    );
  }

  /// Con el estado que le toca por lo que lleva visto.
  Anime get repasada {
    if (tipo == TipoAnime.peli || episodios == null) return this;
    if (vistos >= episodios! && vistos > 0 && estado != EstadoAnime.dejada) {
      return copia(estado: EstadoAnime.vista, vistos: episodios);
    }
    return this;
  }

  bool get deInternet => tmdbId != null || kitsuId != null;

  /// Si las dos vienen de la misma base de datos, dice si son la misma ficha;
  /// si no, no se sabe. En TMDB, pelis y series se numeran por separado.
  bool? mismaFicha(Anime otro) {
    if (kitsuId != null && otro.kitsuId != null) {
      return _fichas.intersection(otro._fichas).isNotEmpty;
    }
    if (tmdbId != null && otro.tmdbId != null) {
      return tipo == otro.tipo && tmdbId == otro.tmdbId;
    }
    return null;
  }

  /// Apunta un episodio más. Si era el último y no hay otro anunciado, la da
  /// por vista.
  Anime conUnoMas(DateTime hoy) {
    final n = vistos + 1;
    if (episodios != null && n > episodios!) return this;
    final quedanPorSalir =
        estreno != null && diasHasta(estreno!.fecha, hoy) >= 0;
    final acabada = n == episodios && !quedanPorSalir;
    return copia(
      vistos: n,
      estado: acabada ? EstadoAnime.vista : EstadoAnime.viendo,
    );
  }

  Anime conEstado(EstadoAnime nuevo) => copia(
    estado: nuevo,
    vistos: nuevo != EstadoAnime.vista
        ? vistos
        : episodios ??
              (temporadas.isEmpty ? vistos : antesDe(temporadas.length)),
  );

  Anime copia({
    String? id,
    String? titulo,
    TipoAnime? tipo,
    EstadoAnime? estado,
    int? vistos,
    int? Function()? episodios,
    int? Function()? nota,
    int? Function()? anio,
    String? Function()? cartel,
    Estreno? Function()? estreno,
    List<Temporada>? temporadas,
    int? kitsuId,
  }) => Anime(
    id: id ?? this.id,
    tmdbId: tmdbId,
    kitsuId: kitsuId ?? this.kitsuId,
    titulo: titulo ?? this.titulo,
    tipo: tipo ?? this.tipo,
    estado: estado ?? this.estado,
    vistos: vistos ?? this.vistos,
    episodios: episodios != null ? episodios() : this.episodios,
    nota: nota != null ? nota() : this.nota,
    anio: anio != null ? anio() : this.anio,
    cartel: cartel != null ? cartel() : this.cartel,
    estreno: estreno != null ? estreno() : this.estreno,
    temporadas: temporadas ?? this.temporadas,
  );

  factory Anime.desdeJson(Map<String, dynamic> j) => Anime(
    id: j['id'] as String,
    titulo: j['titulo'] as String,
    tipo: TipoAnime.values.byName(j['tipo'] as String),
    estado: EstadoAnime.values.byName(j['estado'] as String),
    vistos: j['vistos'] as int? ?? 0,
    episodios: j['episodios'] as int?,
    nota: j['nota'] as int?,
    anio: j['anio'] as int?,
    tmdbId: j['tmdbId'] as int?,
    kitsuId: j['kitsuId'] as int?,
    cartel: j['cartel'] as String?,
    estreno: j['estreno'] == null
        ? null
        : Estreno.desdeJson(j['estreno'] as Map<String, dynamic>),
    temporadas: [
      for (final t in j['temporadas'] as List? ?? const [])
        Temporada.desdeJson(t as Map<String, dynamic>),
    ],
  );

  Map<String, dynamic> aJson() => {
    'id': id,
    'titulo': titulo,
    'tipo': tipo.name,
    'estado': estado.name,
    'vistos': vistos,
    'episodios': episodios,
    'nota': nota,
    'anio': anio,
    'tmdbId': tmdbId,
    if (kitsuId != null) 'kitsuId': kitsuId,
    'cartel': cartel,
    'estreno': estreno?.aJson(),
    if (temporadas.isNotEmpty)
      'temporadas': [for (final t in temporadas) t.aJson()],
  };
}
