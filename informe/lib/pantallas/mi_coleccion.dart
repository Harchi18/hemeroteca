import 'package:collection/collection.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'efectos.dart';
import 'portada.dart';

/// La estantería: las carátulas de todo lo que tienes.
class MiColeccion extends StatefulWidget {
  const MiColeccion({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  State<MiColeccion> createState() => _MiColeccionState();
}

enum _Filtro {
  todas('Todas'),
  sinLeer('Sin leer'),
  incompletas('Incompletas'),
  completas('Completas');

  const _Filtro(this.nombre);
  final String nombre;

  bool pasa(Serie s) => switch (this) {
    todas => true,
    sinLeer => s.porLeer.isNotEmpty,
    incompletas => !s.completa,
    completas => s.completa,
  };
}

enum _Orden {
  titulo('Por título'),
  recientes('Últimas añadidas'),
  tomos('Más tomos');

  const _Orden(this.nombre);
  final String nombre;

  int comparar(Serie a, Serie b) => switch (this) {
    titulo => 0,
    // El `id` es el momento en que se añadió.
    recientes => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0),
    tomos => b.tengo.length - a.tengo.length,
  };
}

class _MiColeccionState extends State<MiColeccion> {
  _Filtro _filtro = _Filtro.todas;
  _Orden _orden = _Orden.titulo;

  Coleccion get coleccion => widget.coleccion;

  @override
  Widget build(BuildContext context) {
    final todas = coleccion.estanteria;
    final series = todas.where(_filtro.pasa).toList();
    if (_orden != _Orden.titulo) {
      // Ya vienen por título: a igualdad, se queda ese orden.
      mergeSort(series, compare: _orden.comparar);
    }
    if (todas.isEmpty) {
      return const Vacio(
        titulo: 'Tu estantería está vacía',
        detalle: 'Busca un manga, tócalo y di qué tomos tienes.',
      );
    }
    final t = Theme.of(context);
    final tomos = series.fold(0, (n, s) => n + s.tengo.length);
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
            22 +
            escala.scale(14) * 1.2 * 2 +
            escala.scale(12) * 1.4 * lineas;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${series.length} '
                        '${series.length == 1 ? 'serie' : 'series'}, '
                        '$tomos ${tomos == 1 ? 'tomo' : 'tomos'}',
                        style: t.textTheme.bodyLarge?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    PopupMenuButton<_Orden>(
                      tooltip: 'Ordenar',
                      icon: const Icon(Icons.sort),
                      initialValue: _orden,
                      onSelected: (o) => setState(() => _orden = o),
                      itemBuilder: (_) => [
                        for (final o in _Orden.values)
                          PopupMenuItem(value: o, child: Text(o.nombre)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 12),
              sliver: SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final f in _Filtro.values)
                        ChoiceChip(
                          label: Text(f.nombre),
                          showCheckmark: false,
                          selected: _filtro == f,
                          onSelected: (_) => setState(() => _filtro = f),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (series.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Vacio(
                  titulo: 'Ninguna por aquí',
                  detalle: 'Prueba con otro filtro.',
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
              Portada.de(serie, ancho: ancho, vuelo: 'serie-${serie.id}'),
              const SizedBox(height: 6),
              // Sin saber cuántos hay, una barra llena parecería completa.
              if (serie.total ?? serie.publicados case final n? when n > 0)
                Barra(valor: serie.tengo.length / n, alto: 4)
              else
                const SizedBox(height: 4),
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
