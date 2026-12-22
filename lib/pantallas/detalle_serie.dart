import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../datos/coleccion.dart';
import '../datos/manga_updates.dart';
import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'buscar_manga.dart';
import 'editar_serie.dart';
import 'efectos.dart';
import 'portada.dart';
import 'tomo.dart';

class DetalleSerie extends StatelessWidget {
  const DetalleSerie({super.key, required this.coleccion, required this.id});

  final Coleccion coleccion;
  final String id;

  Future<void> _borrar(BuildContext context, Serie serie) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Borrar ${serie.titulo}?'),
        content: const Text('Se borra la serie con sus tomos marcados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar serie'),
          ),
        ],
      ),
    );
    if (si != true || !context.mounted) return;
    Navigator.pop(context);
    await coleccion.quitar(serie.id);
  }

  Future<void> _apuntarFecha(BuildContext context, int tomo) async {
    final hoy = soloDia(coleccion.hoy);
    final apuntada = coleccion.porId(id)?.lanzamientoDe(tomo)?.fecha;
    final fecha = await showDatePicker(
      context: context,
      helpText: 'Cuándo sale el tomo $tomo',
      initialDate: apuntada != null && apuntada.isAfter(hoy) ? apuntada : hoy,
      firstDate: hoy,
      lastDate: DateTime(hoy.year + 3, 12, 31),
    );
    if (fecha != null) await coleccion.apuntarFecha(id, tomo, fecha);
  }

  /// Quitar un tomo por error se nota tarde, en la tienda: se puede deshacer.
  void _tocar(BuildContext context, Serie serie, int tomo) {
    final loTenia = serie.tengo.contains(tomo);
    coleccion.marcar(id, tomo, tengo: !loTenia);
    if (loTenia) {
      avisar(
        context,
        'Quitado el $tomo',
        deshacer: () => coleccion.marcar(id, tomo, tengo: true),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (!serie.completa && (coleccion.porId(id)?.completa ?? false)) {
      celebrar(
        context,
        lema: '¡COMPLETA!',
        titulo: serie.titulo,
        cartel: serie.cartel,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: coleccion,
    builder: (context, _) {
      final serie = coleccion.porId(id);
      if (serie == null) return const Scaffold();
      final t = Theme.of(context);
      final gris = t.colorScheme.onSurfaceVariant;
      final toca = serie.ultimoMio + 1;
      final puedeSalirOtro = serie.total == null || toca <= serie.total!;
      final salida = serie.lanzamientoDe(toca);
      // De uno que ya está en las tiendas no hay fecha que apuntar.
      final yaSalio = (serie.publicados ?? 0) >= toca;
      return PaginaConFondo(
        cartel: serie.cartel,
        acciones: [
            IconButton(
              tooltip: 'Editar serie',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      EditarSerie(coleccion: coleccion, serie: serie),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Borrar serie',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _borrar(context, serie),
            ),
          ],
        children: [
              _Cabecera(
                serie: serie,
                alTocarPortada: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        BuscarManga(coleccion: coleccion, paraCaratula: serie),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (
                    var n = serie.tengo.contains(0) ? 0 : 1;
                    n <= serie.tomosVisibles;
                    n++
                  )
                    Tomo(
                      numero: n,
                      titulo: serie.titulo,
                      tengo: serie.tengo.contains(n),
                      leido: serie.leidos.contains(n),
                      alTocar: () => _tocar(context, serie, n),
                      alMantener: () => coleccion.marcarLeido(
                        id,
                        n,
                        leido: !serie.leidos.contains(n),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Toca para marcar que lo tienes. Mantén pulsado para marcarlo como leído.',
                style: t.textTheme.bodyMedium?.copyWith(color: gris),
              ),
              if (puedeSalirOtro && !yaSalio) ...[
                const SizedBox(height: 24),
                if (salida != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Tomo $toca: ${diaYMes(salida.fecha)} de '
                      '${salida.fecha.year}. '
                      '${cuentaAtras(salida.fecha, coleccion.hoy)}.',
                      style: t.textTheme.bodyLarge,
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _apuntarFecha(context, toca),
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        salida == null
                            ? 'Apuntar cuándo sale el $toca'
                            : 'Cambiar fecha',
                      ),
                    ),
                    if (salida?.manual ?? false)
                      TextButton(
                        onPressed: () => coleccion.apuntarFecha(id, toca, null),
                        child: const Text('Quitar fecha'),
                      ),
                  ],
                ),
              ],
              if (serie.mangaUpdatesId case final ficha?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TextButton.icon(
                      onPressed: () => launchUrl(
                        MangaUpdates.pagina(ficha),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Ver en MangaUpdates'),
                    ),
                  ),
                ),
        ],
      );
    },
  );
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.serie, required this.alTocarPortada});

  final Serie serie;
  final VoidCallback alTocarPortada;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: 'Cambiar carátula',
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: alTocarPortada,
            child: Portada(
              titulo: serie.titulo,
              cartel: serie.cartel,
              ancho: 112,
              vuelo: 'serie-${serie.id}',
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  serie.titulo,
                  style: const TextStyle(
                    fontFamily: letraRotulo,
                    fontSize: 21,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (serie.editorial.isNotEmpty) serie.editorial,
                  cuantosTomos(serie),
                ].join(', '),
                style: t.textTheme.bodyLarge?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
