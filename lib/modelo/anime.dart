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
    this.cartel,
    this.estreno,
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

  /// Ruta del cartel en TMDB, sin el servidor.
  final String? cartel;
  final Estreno? estreno;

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
    vistos: nuevo == EstadoAnime.vista ? (episodios ?? vistos) : vistos,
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
  }) => Anime(
    id: id ?? this.id,
    tmdbId: tmdbId,
    titulo: titulo ?? this.titulo,
    tipo: tipo ?? this.tipo,
    estado: estado ?? this.estado,
    vistos: vistos ?? this.vistos,
    episodios: episodios != null ? episodios() : this.episodios,
    nota: nota != null ? nota() : this.nota,
    anio: anio != null ? anio() : this.anio,
    cartel: cartel != null ? cartel() : this.cartel,
    estreno: estreno != null ? estreno() : this.estreno,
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
    cartel: j['cartel'] as String?,
    estreno: j['estreno'] == null
        ? null
        : Estreno.desdeJson(j['estreno'] as Map<String, dynamic>),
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
    'cartel': cartel,
    'estreno': estreno?.aJson(),
  };
}
