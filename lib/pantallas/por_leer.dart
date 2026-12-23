import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'efectos.dart';
import 'pagina_tomo.dart';
import 'portada.dart';

/// La pila de lectura: de cada serie, el siguiente tomo que te toca leer.
class PorLeer extends StatelessWidget {
  const PorLeer({super.key, required this.coleccion});

  final Coleccion coleccion;

  Future<void> _todoLeido(BuildContext context) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Ya los has leído todos?'),
        content: const Text(
          'Marca como leídos todos los tomos que tienes. Los que compres a '
          'partir de ahora irán a la pila.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Marcar todos'),
          ),
        ],
      ),
    );
    if (si ?? false) await coleccion.todaLaPilaLeida();
  }

  @override
  Widget build(BuildContext context) {
    final pila = coleccion.pila;
    if (pila.isEmpty) {
      return Vacio(
        titulo: coleccion.totalTomos == 0
            ? 'Nada que leer todavía'
            : '¡Al día!',
        detalle: coleccion.totalTomos == 0
            ? 'Cuando tengas tomos, aquí verás cuál te toca leer.'
            : 'Has leído todo lo que tienes. Lo próximo que compres saldrá '
                  'aquí.',
      );
    }
    final total = pila.fold(0, (n, s) => n + s.porLeer.length);
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$total ${total == 1 ? 'tomo' : 'tomos'} por leer',
                style: t.textTheme.bodyLarge?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _todoLeido(context),
              child: const Text('Ya los he leído'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final s in pila)
          Padding(
            key: ValueKey(s.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: _Fila(serie: s, coleccion: coleccion),
          ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.serie, required this.coleccion});

  final Serie serie;
  final Coleccion coleccion;

  void _leido(BuildContext context, int tomo) {
    coleccion.marcarLeido(serie.id, tomo, leido: true, hoyMismo: true);
    avisar(
      context,
      '${serie.titulo} $tomo, leído',
      deshacer: () => coleccion.restaurarTomo(serie, tomo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final faltan = serie.porLeer;
    final tomo = faltan.first;
    final leidos = serie.tengo.length - faltan.length;
    final resto = faltan.length - 1;
    return Material(
      color: t.colorScheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: t.colorScheme.outline.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PaginaTomo(coleccion: coleccion, id: serie.id, tomo: tomo),
          ),
        ),
        onLongPress: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DetalleSerie(coleccion: coleccion, id: serie.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
          child: Row(
            children: [
              // Cada vez que se lee uno, cae el sello.
              SelloAlCambiar(
                valor: leidos,
                child: Portada(
                  titulo: serie.titulo,
                  cartel: coleccion.portadaDe(serie, tomo) ?? serie.cartel,
                  ancho: 60,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serie.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (serie.total == 1) 'Tomo único' else 'Tomo $tomo',
                        if (resto > 0) 'y $resto más',
                      ].join(' '),
                      style: t.textTheme.bodyMedium?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ExcludeSemantics(
                      child: Barra(valor: leidos / serie.tengo.length),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'He leído ${serie.titulo} $tomo',
                icon: const Icon(Icons.done_all, size: 26),
                onPressed: () => _leido(context, tomo),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
