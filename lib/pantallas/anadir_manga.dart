import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../datos/manga_updates.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'elegir_tomos.dart';

/// Abre la serie si ya está o, si no, pregunta qué tomos tienes y la añade.
Future<void> anadirManga(
  BuildContext context,
  Coleccion coleccion,
  MangaEncontrado m, {
  Future<int?>? total,
  Future<MangaEncontrado?>? enEspana,
}) async {
  final mia = coleccion.serieComo(m.titulo, m.editorial);
  if (mia != null && !mia.soloBuscada) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetalleSerie(coleccion: coleccion, id: mia.id),
      ),
    );
    return;
  }
  final elegido = await Navigator.of(context).push(
    MaterialPageRoute<TomosElegidos>(
      builder: (_) => ElegirTomos(manga: m, total: total, enEspana: enEspana),
    ),
  );
  if (elegido == null || !context.mounted) return;
  final nueva =
      mia?.copia(
        tengo: elegido.tengo,
        quiero: mia.quiero.difference(elegido.tengo),
        total: () => elegido.total ?? mia.total,
      ) ??
      Serie(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        titulo: m.titulo,
        editorial: m.editorial,
        tengo: elegido.tengo,
        total: elegido.total,
        cartel: m.cartel,
        mangaUpdatesId: m.id,
      );
  avisar(
    context,
    '${m.titulo}, en tu colección',
    deshacer: () =>
        mia == null ? coleccion.quitar(nueva.id) : coleccion.poner(mia),
  );
  await coleccion.poner(nueva);
}
