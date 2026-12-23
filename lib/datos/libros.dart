import '../modelo/serie.dart';
import 'bne.dart';
import 'catalogo.dart' show FichaCatalogo, normalizar;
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
Pista? buscarEnCatalogo(String isbn, List<FichaCatalogo> fichas) {
  for (final f in fichas) {
    final codigos = f.codigos;
    if (codigos[isbn] case final tomo?) {
      return Pista(
        edicion: EdicionBne(
          titulo: f.titulo,
          editorial: f.editorial,
          codigos: codigos,
        ),
        tomo: tomo,
      );
    }
  }
  return null;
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

/// Tu serie con ese título, contando que la española lleve coletilla:
/// «Kagurabachi (Edición especial)».
Serie? serieLlamada(String titulo, List<Serie> series) {
  for (final t in variantes(titulo)) {
    for (final s in series) {
      if (normalizar(s.titulo) == normalizar(t)) return s;
    }
  }
  final entero = normalizar(titulo);
  for (final s in series) {
    // Solo la primera variante es el título entero de la tuya.
    if (variantes(s.titulo).skip(1).any((v) => normalizar(v) == entero)) {
      return s;
    }
  }
  return null;
}
