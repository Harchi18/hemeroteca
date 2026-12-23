/// Una lista con el nombre que quiera el usuario: «Para regalar», «Favoritos».
class Lista {
  const Lista({
    required this.id,
    required this.nombre,
    this.series = const {},
    this.animes = const {},
  });

  final String id;
  final String nombre;

  /// Los `id` de lo que hay dentro, en el orden en que se metió.
  final Set<String> series;
  final Set<String> animes;

  Lista copia({String? nombre, Set<String>? series, Set<String>? animes}) =>
      Lista(
        id: id,
        nombre: nombre ?? this.nombre,
        series: series ?? this.series,
        animes: animes ?? this.animes,
      );

  factory Lista.desdeJson(Map<String, dynamic> j) => Lista(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    series: {...(j['series'] as List? ?? const []).cast<String>()},
    animes: {...(j['animes'] as List? ?? const []).cast<String>()},
  );

  Map<String, dynamic> aJson() => {
    'id': id,
    'nombre': nombre,
    'series': [...series],
    'animes': [...animes],
  };
}
