import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/avisos.dart';
import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'editar_anime.dart';

class Proximos extends StatelessWidget {
  const Proximos({
    super.key,
    required this.coleccion,
    required this.ajustes,
    required this.avisador,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;
  final Avisador avisador;

  Future<void> _cambiarAvisos(BuildContext context, bool si) async {
    if (!si) return ajustes.ponerAvisos(false);
    final permitido = await avisador.pedirPermiso();
    await ajustes.ponerAvisos(permitido);
    if (!permitido && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Android no deja avisarte. Permite las notificaciones de '
            'Hemeroteca en los ajustes del móvil.',
          ),
        ),
      );
    }
  }

  void _abrir(BuildContext context, Salida s) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => s.serie != null
          ? DetalleSerie(coleccion: coleccion, id: s.serie!.id)
          : EditarAnime(coleccion: coleccion, anime: s.anime),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final salidas = coleccion.proximas;
    final t = Theme.of(context);
    final filas = <Widget>[
      SwitchListTile(
        title: const Text('Avisarme el día que salgan'),
        value: ajustes.avisos,
        onChanged: (si) => _cambiarAvisos(context, si),
      ),
    ];
    if (salidas.isEmpty) {
      return Column(
        children: [
          ...filas,
          const Expanded(
            child: Vacio(
              titulo: 'Sin fechas por ahora',
              detalle:
                  'Aquí saldrán los tomos y episodios anunciados de lo que '
                  'sigues. En cada serie puedes apuntar una fecha tú.',
            ),
          ),
        ],
      );
    }
    String? mes;
    for (final s in salidas) {
      final suMes = mesYAnio(s.fecha);
      if (suMes != mes) {
        mes = suMes;
        filas.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Semantics(
              header: true,
              child: Text(
                suMes,
                style: t.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
      }
      filas.add(
        ListTile(
          leading: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: papelDe(s.titulo),
              borderRadius: BorderRadius.circular(6),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${s.fecha.day}',
                style: const TextStyle(
                  color: tinta,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          title: Text(
            s.titulo,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${s.detalle}, ${cuentaAtras(s.fecha, coleccion.hoy).toLowerCase()}',
          ),
          trailing: ExcludeSemantics(
            child: Icon(
              s.serie != null
                  ? Icons.menu_book_outlined
                  : Icons.live_tv_outlined,
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          onTap: () => _abrir(context, s),
        ),
      );
    }
    return ListView(children: filas);
  }
}
