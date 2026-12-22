import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'editar_serie.dart';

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
    final avisos = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (!loTenia) return;
    avisos.showSnackBar(
      SnackBar(
        persist: false,
        content: Text('Quitado el $tomo'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => coleccion.marcar(id, tomo, tengo: true),
        ),
      ),
    );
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
      return Scaffold(
        appBar: AppBar(
          actions: [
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
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              Semantics(
                header: true,
                child: Text(
                  serie.titulo,
                  style: t.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              if (serie.editorial.isNotEmpty)
                Text(
                  serie.editorial,
                  style: t.textTheme.bodyLarge?.copyWith(color: gris),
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
                    _Tomo(
                      numero: n,
                      papel: papelDe(serie.titulo),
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
              if (puedeSalirOtro) ...[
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
            ],
          ),
        ),
      );
    },
  );
}

class _Tomo extends StatelessWidget {
  const _Tomo({
    required this.numero,
    required this.papel,
    required this.tengo,
    required this.leido,
    required this.alTocar,
    required this.alMantener,
  });

  final int numero;
  final Color papel;
  final bool tengo;
  final bool leido;
  final VoidCallback alTocar;
  final VoidCallback alMantener;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label:
          'Tomo $numero, ${tengo ? 'lo tienes' : 'te falta'}'
          '${leido ? ', leído' : ''}',
      excludeSemantics: true,
      onTap: alTocar,
      onLongPress: alMantener,
      child: Material(
        color: tengo ? papel : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: tengo ? BorderSide.none : BorderSide(color: esquema.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alTocar,
          onLongPress: alMantener,
          child: SizedBox(
            width: 52,
            height: 68,
            child: Stack(
              children: [
                Center(
                  // Con la letra muy grande, «100» se partiría en dos líneas y
                  // se leería otro tomo.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$numero',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: tengo ? FontWeight.w900 : FontWeight.w400,
                        color: tengo ? tinta : esquema.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (leido)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Icon(
                      Icons.done_all,
                      size: 16,
                      color: tengo ? tinta : esquema.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
