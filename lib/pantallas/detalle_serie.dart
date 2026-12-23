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
import 'listas.dart';
import 'pagina_tomo.dart';
import 'portada.dart';
import 'tomo_portada.dart';

enum _Accion {
  leidos('Marcar todos como leídos'),
  listas('Meter en una lista'),
  editar('Editar serie'),
  borrar('Borrar serie');

  const _Accion(this.nombre);
  final String nombre;
}

class DetalleSerie extends StatefulWidget {
  const DetalleSerie({super.key, required this.coleccion, required this.id});

  final Coleccion coleccion;
  final String id;

  @override
  State<DetalleSerie> createState() => _DetalleSerieState();
}

class _DetalleSerieState extends State<DetalleSerie> {
  /// Tocar un tomo lo marca, en vez de abrir su ficha.
  bool _marcando = false;

  Coleccion get coleccion => widget.coleccion;
  String get id => widget.id;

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
        deshacer: () => coleccion.restaurarTomo(serie, tomo),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (!serie.completa && (coleccion.porId(id)?.completa ?? false)) {
      final vista = celebrar(
        context,
        lema: '¡COMPLETA!',
        titulo: serie.titulo,
        cartel: serie.caratula,
      );
      if (!vista) avisar(context, '${serie.titulo}, completa');
    }
  }

  void _hacer(_Accion accion, Serie serie) {
    switch (accion) {
      case _Accion.leidos:
        coleccion.todoLeido(id);
        avisar(
          context,
          'Todos leídos',
          deshacer: () async {
            final ahora = coleccion.porId(id);
            if (ahora != null) {
              await coleccion.poner(ahora.copia(leidos: serie.leidos));
            }
          },
        );
      case _Accion.listas:
        elegirListas(context, coleccion, id);
      case _Accion.editar:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EditarSerie(coleccion: coleccion, serie: serie),
          ),
        );
      case _Accion.borrar:
        _borrar(context, serie);
    }
  }

  Widget _rejilla(Serie serie) => SliverLayoutBuilder(
    builder: (context, medidas) {
      const hueco = 10.0;
      final libre = medidas.crossAxisExtent;
      final columnas = (libre / 92).floor().clamp(3, 10);
      final ancho = (libre - hueco * (columnas - 1)) / columnas;
      final primero = serie.primerTomo;
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columnas,
          crossAxisSpacing: hueco,
          mainAxisSpacing: hueco,
          childAspectRatio: 2 / 3,
        ),
        itemCount: serie.tomosVisibles - primero + 1,
        itemBuilder: (context, i) {
          final n = i + primero;
          return TomoPortada(
            key: ValueKey(n),
            numero: n,
            titulo: serie.titulo,
            portada:
                serie.portadaDe(n) ?? (serie.total == 1 ? serie.cartel : null),
            respaldo: serie.otraPortadaDe(n),
            tengo: serie.tengo.contains(n),
            leido: serie.leidos.contains(n),
            busco: serie.quiero.contains(n),
            sale: switch (serie.lanzamientoDe(n)) {
              final l? when !l.haSalido(coleccion.hoy) => diaCorto(l.fecha),
              _ => null,
            },
            ancho: ancho,
            vuelo: 'tomo-$id-$n',
            alTocar: () => _marcando ? _tocar(context, serie, n) : _abrir(n),
            alMantener: () => _marcando
                ? coleccion.marcarLeido(id, n, leido: !serie.leidos.contains(n))
                : _tocar(context, serie, n),
          );
        },
      );
    },
  );

  void _abrir(int n) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PaginaTomo(coleccion: coleccion, id: id, tomo: n),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: coleccion,
    builder: (context, _) {
      final serie = coleccion.porId(id);
      if (serie == null) return const Scaffold();
      final t = Theme.of(context);
      final grande = MediaQuery.textScalerOf(context).scale(10) > 14;
      final gris = t.colorScheme.onSurfaceVariant;
      final toca = serie.ultimoMio + 1;
      final puedeSalirOtro = serie.total == null || toca <= serie.total!;
      final salida = serie.lanzamientoDe(toca);
      // De uno que ya está en las tiendas no hay fecha que apuntar.
      final yaSalio = (serie.publicados ?? 0) >= toca;
      return PaginaConFondo(
        cartel: serie.caratula,
        acciones: [
          PopupMenuButton<_Accion>(
            tooltip: 'Más opciones',
            onSelected: (a) => _hacer(a, serie),
            itemBuilder: (_) => [
              for (final a in _Accion.values)
                if (a != _Accion.leidos || serie.porLeer.isNotEmpty)
                  PopupMenuItem(value: a, child: Text(a.nombre)),
            ],
          ),
        ],
        rejilla: _rejilla(serie),
        pie: [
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
          const SizedBox(height: 14),
          Flex(
            // Con la letra grande, uno debajo del otro.
            direction: grande ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: grande
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Flexible(
                flex: grande ? 0 : 1,
                fit: grande ? FlexFit.loose : FlexFit.tight,
                child: Text(
                  _marcando
                      ? 'Toca los que tienes. Mantén pulsado los que has leído.'
                      : 'Toca un tomo para ver su ficha.',
                  style: t.textTheme.bodyMedium?.copyWith(color: gris),
                ),
              ),
              const SizedBox(width: 8),
              if (_marcando)
                FilledButton(
                  onPressed: () => setState(() => _marcando = false),
                  child: const Text('Listo'),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => setState(() => _marcando = true),
                  icon: const Icon(Icons.checklist),
                  label: const Text('Marcar tomos'),
                ),
            ],
          ),
          const SizedBox(height: 12),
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
            child: Portada.de(serie, ancho: 112, vuelo: 'serie-${serie.id}'),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Text(
                    serie.titulo,
                    style: const TextStyle(
                      fontFamily: letraRotulo,
                      fontSize: 21,
                      height: 1.2,
                    ),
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
              if (serie.sitio.isNotEmpty)
                Text(serie.sitio, style: t.textTheme.bodyLarge),
              if (serie.total != null && serie.tengo.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Barra(
                    valor: serie.tengo.length / serie.total!,
                    alto: 8,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
