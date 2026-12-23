import '../modelo/serie.dart';
import 'bne.dart';
import 'catalogo.dart' show Catalogo, normalizar;
import 'manga_updates.dart' show variantes;

/// Lo que se ha averiguado de un código desconocido.
class Pista {
  const Pista({required this.edicion, this.serie, this.tomo});

  final EdicionBne edicion;

  /// La tuya, si es de una que ya tienes.
  final Serie? serie;
  final int? tomo;
}

/// Lo que dice el catálogo de la app, sin salir a internet.
Pista? buscarEnCatalogo(String isbn, Catalogo catalogo, List<Serie> series) {
  final f = catalogo.conIsbn(isbn);
  if (f == null) return null;
  return Pista(
    edicion: EdicionBne(
      titulo: f.titulo,
      editorial: f.editorial,
      codigos: f.codigos,
    ),
    serie: series.where(f.es).firstOrNull,
    tomo: f.codigos[isbn],
  );
}

/// Pregunta a la Biblioteca Nacional qué libro es. Null si no lo conoce;
/// lanza `ErrorBusqueda` si no se ha podido preguntar.
Future<Pista?> buscarLibro(String isbn, List<Serie> series) async {
  final bne = BibliotecaNacional();
  try {
    final e = await bne.porIsbn(isbn);
    return e == null ? null : pistaDe(e, isbn, series);
  } finally {
    bne.cerrar();
  }
}

Pista pistaDe(EdicionBne e, String isbn, List<Serie> series) {
  // Con el mismo nombre pero de otra editorial es otra edición.
  final serie = serieLlamada(e.titulo, [
    for (final s in series)
      if (s.editorial.isEmpty ||
          e.editorial.isEmpty ||
          mismaCasa(s.editorial, e.editorial))
        s,
  ]);
  return Pista(
    edicion: e,
    serie: serie,
    tomo: e.codigos[isbn] ?? (serie?.total == 1 ? 1 : null),
  );
}

/// Tu serie con ese título, aunque el tuyo lleve la edición detrás:
/// «Kagurabachi (Edición especial)». Al revés no: el libro «Boruto: Two Blue
/// Vortex» no es de tu serie «Boruto».
Serie? serieLlamada(String titulo, List<Serie> series) {
  final n = normalizar(titulo);
  return series.where((s) => normalizar(s.titulo) == n).firstOrNull ??
      series
          .where((s) => variantes(s.titulo).any((v) => normalizar(v) == n))
          .firstOrNull;
}
