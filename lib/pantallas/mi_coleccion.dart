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
        final escala = MediaQuery.textScalerOf(context);
        final letra = escala.scale(14) / 14;
        final libre = medidas.maxWidth - 32;
        final columnas = (libre / (104 * letra.clamp(1, 1.6))).floor().clamp(
          2,
          8,
        );
        final ancho = (libre - 12 * (columnas - 1)) / columnas;
        final lineas = letra > 1.3 ? 2 : 1;
        final alto =
            ancho * 1.5 +
            12 +
            escala.scale(14) * 1.2 * 2 +
            escala.scale(12) * 1.4 * lineas;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '${series.length} ${series.length == 1 ? 'serie' : 'series'}, '
                  '${coleccion.totalTomos} '
                  '${coleccion.totalTomos == 1 ? 'tomo' : 'tomos'}',
                  style: t.textTheme.bodyLarge?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columnas,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 8,
                  mainAxisExtent: alto,
                ),
                itemCount: series.length,
                itemBuilder: (_, i) => _Serie(
                  key: ValueKey(series[i].id),
                  serie: series[i],
                  ancho: ancho,
                  lineas: lineas,
                  coleccion: coleccion,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Serie extends StatelessWidget {
  const _Serie({
    super.key,
    required this.serie,
    required this.lineas,
    required this.ancho,
    required this.coleccion,
  });

  final Serie serie;
  final double ancho;
  final int lineas;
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
                maxLines: lineas,
                overflow: TextOverflow.ellipsis,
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
