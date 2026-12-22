import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'detalle_serie.dart';

class MiColeccion extends StatelessWidget {
  const MiColeccion({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final series = coleccion.series;
    if (series.isEmpty) {
      return const Vacio(
        titulo: 'Tu estantería está vacía',
        detalle: 'Añade una serie. Puedes meter los tomos de golpe, como «1-14, 16».',
      );
    }
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            '${series.length} ${series.length == 1 ? 'serie' : 'series'} · '
            '${coleccion.totalTomos} '
            '${coleccion.totalTomos == 1 ? 'tomo' : 'tomos'}',
            style: t.textTheme.bodyLarge?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final s in series)
          ListTile(
            leading: Container(
              width: 10,
              height: 44,
              decoration: BoxDecoration(
                color: papelDe(s.titulo),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            minLeadingWidth: 10,
            title: Text(
              s.titulo,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(_resumen(s)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DetalleSerie(coleccion: coleccion, id: s.id),
              ),
            ),
          ),
      ],
    );
  }

  String _resumen(Serie s) {
    final tomos = s.total == null
        ? '${s.tengo.length} ${s.tengo.length == 1 ? 'tomo' : 'tomos'}'
        : '${s.tengo.length} de ${s.total}';
    return [
      if (s.editorial.isNotEmpty) s.editorial,
      tomos,
      if (s.completa) 'Completa',
    ].join(' · ');
  }
}
