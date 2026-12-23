import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../modelo/anime.dart';
import 'efectos.dart';

/// Las temporadas de un anime, una debajo de otra. Con un toque se da por vista
/// una entera; al abrirla se elige el episodio.
class Temporadas extends StatefulWidget {
  const Temporadas({super.key, required this.anime, required this.alVer});

  final Anime anime;

  /// Hasta qué episodio, contando desde el primero de todos.
  final ValueChanged<int> alVer;

  @override
  State<Temporadas> createState() => _TemporadasState();
}

class _TemporadasState extends State<Temporadas> {
  int? _abierta;

  Anime get _a => widget.anime;

  void _ver(int hasta) {
    HapticFeedback.selectionClick();
    widget.alVer(hasta);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, t) in _a.temporadas.indexed) _temporada(context, i, t),
    ],
  );

  Widget _temporada(BuildContext context, int i, Temporada temporada) {
    final t = Theme.of(context);
    final vistos = _a.vistosDe(i);
    final total = temporada.episodios;
    final entera = total != null && total > 0 && vistos >= total;
    final nombre = _a.temporadas.length == 1
        ? 'Episodios'
        : 'Temporada ${i + 1}';
    final abierta = _abierta == i;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: t.colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: t.colorScheme.outline.withValues(alpha: 0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: () => setState(() => _abierta = abierta ? null : i),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            nombre,
                            style: t.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (temporada.titulo case final suyo?)
                            Text(suyo, style: t.textTheme.bodyMedium),
                          Text(
                            [
                              total == null
                                  ? (vistos == 0
                                        ? 'Sin fecha de final'
                                        : 'Visto hasta el $vistos')
                                  : '$vistos de $total',
                              if (temporada.anio != null) '${temporada.anio}',
                            ].join(', '),
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (total != null && total > 0)
                            Barra(valor: vistos / total),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      abierta ? Icons.expand_less : Icons.expand_more,
                      semanticLabel: abierta
                          ? 'Cerrar $nombre'
                          : 'Elegir episodio',
                    ),
                    if (total != null && total > 0)
                      BotonMarca(
                        ayuda: entera
                            ? '$nombre: quitar'
                            : '$nombre: vista entera',
                        marcado: entera,
                        icono: Icons.check_circle_outline,
                        iconoMarcado: Icons.check_circle,
                        alPulsar: () =>
                            _ver(_a.antesDe(i) + (entera ? 0 : total)),
                      )
                    else
                      const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
            if (abierta) _episodios(i, total ?? vistos + 12, vistos),
          ],
        ),
      ),
    );
  }

  Widget _episodios(int i, int cuantos, int vistos) => SizedBox(
    // Hay series de más de mil: se montan solo los que se ven.
    height: cuantos > 40 ? 260 : null,
    child: GridView.builder(
      shrinkWrap: cuantos <= 40,
      physics: cuantos <= 40 ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 58,
        mainAxisExtent: 48,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: cuantos,
      itemBuilder: (context, n) => _Episodio(
        numero: n + 1,
        visto: n < vistos,
        // Tocar el último visto lo quita.
        alTocar: () => _ver(_a.antesDe(i) + (n + 1 == vistos ? n : n + 1)),
      ),
    ),
  );
}

class _Episodio extends StatelessWidget {
  const _Episodio({
    required this.numero,
    required this.visto,
    required this.alTocar,
  });

  final int numero;
  final bool visto;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: visto,
      label: 'Episodio $numero${visto ? ', visto' : ''}',
      excludeSemantics: true,
      onTap: alTocar,
      child: AnimatedContainer(
        duration: Duration(milliseconds: sinMovimiento(context) ? 0 : 200),
        decoration: BoxDecoration(
          color: visto ? c.primary : c.primary.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: visto ? c.primary : c.outline),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: alTocar,
            child: Center(
              child: FittedBox(
                child: Text(
                  '$numero',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: visto ? c.onPrimary : c.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
