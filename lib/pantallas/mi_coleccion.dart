import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'portada.dart';

/// La estantería: las carátulas de todo lo que tienes.
class MiColeccion extends StatelessWidget {
  const MiColeccion({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final series = coleccion.series;
    if (series.isEmpty) {
      return const Vacio(
        titulo: 'Tu estantería está vacía',
        detalle: 'Busca un manga, tócalo y di qué tomos tienes.',
      );
    }
    final t = Theme.of(context);
    return LayoutBuilder(
      builder: (context, medidas) {
        // Con la letra grande, menos columnas para que quepan los títulos.
        final letra = MediaQuery.textScalerOf(context).scale(1);
        final libre = medidas.maxWidth - 32;
        final columnas = (libre / (104 * letra.clamp(1, 1.6))).floor().clamp(
          2,
          8,
        );
        final ancho = (libre - 12 * (columnas - 1)) / columnas;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${series.length} ${series.length == 1 ? 'serie' : 'series'}, '
                '${coleccion.totalTomos} '
                '${coleccion.totalTomos == 1 ? 'tomo' : 'tomos'}',
                style: t.textTheme.bodyLarge?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 16,
                children: [
                  for (final s in series)
                    _Serie(serie: s, ancho: ancho, coleccion: coleccion),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Serie extends StatelessWidget {
  const _Serie({
    required this.serie,
    required this.ancho,
    required this.coleccion,
  });

  final Serie serie;
  final double ancho;
  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DetalleSerie(coleccion: coleccion, id: serie.id),
          ),
        ),
        child: SizedBox(
          width: ancho,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Portada(
                titulo: serie.titulo,
                cartel: serie.cartel,
                ancho: ancho,
                vuelo: 'serie-${serie.id}',
              ),
              const SizedBox(height: 6),
              Text(
                serie.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              Text(
                cuantosTomos(serie),
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
