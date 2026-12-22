import 'package:flutter/material.dart';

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

  Future<void> _apuntarFecha(BuildContext context, Serie serie) async {
    final hoy = soloDia(coleccion.hoy);
    final tomo = serie.ultimoMio + 1;
    final fecha = await showDatePicker(
      context: context,
      helpText: 'Fecha de salida del tomo $tomo',
      initialDate: hoy,
      firstDate: hoy,
      lastDate: DateTime(hoy.year + 3, 12, 31),
    );
    if (fecha == null) return;
    await coleccion.poner(
      serie.copia(
        lanzamientos: [
          for (final l in serie.lanzamientos)
            if (l.tomo != tomo) l,
          Lanzamiento(tomo: tomo, fecha: fecha, manual: true),
        ],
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
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            Text(
              serie.titulo,
              style: t.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: -0.8,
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
                for (var n = 1; n <= serie.tomosVisibles; n++)
                  _Tomo(
                    numero: n,
                    papel: papelDe(serie.titulo),
                    tengo: serie.tengo.contains(n),
                    leido: serie.leidos.contains(n),
                    alTocar: () => coleccion.cambiarTengo(id, n),
                    alMantener: () => coleccion.cambiarLeido(id, n),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Toca para marcar que lo tienes. Mantén pulsado para marcarlo leído.',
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
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _apuntarFecha(context, serie),
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    salida == null
                        ? 'Apuntar cuándo sale el $toca'
                        : 'Cambiar fecha',
                  ),
                ),
              ),
            ],
          ],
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
                  child: Text(
                    '$numero',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: tengo ? FontWeight.w900 : FontWeight.w400,
                      color: tengo ? tinta : esquema.onSurfaceVariant,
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
