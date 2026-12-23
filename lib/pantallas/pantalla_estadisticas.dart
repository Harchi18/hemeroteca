import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/estadisticas.dart';
import '../modelo/fechas.dart';
import '../modelo/ficha_tomo.dart';
import '../tema.dart';
import 'efectos.dart';

/// Tu colección en números.
class PantallaEstadisticas extends StatelessWidget {
  const PantallaEstadisticas({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final e = Estadisticas(coleccion.series, coleccion.animes, coleccion.hoy);
    if (e.tomos == 0 && e.episodios == 0 && e.pelis == 0) {
      return const Vacio(
        titulo: 'Aún no hay números',
        detalle: 'Añade tu manga y tu anime y aquí verás cuánto llevas.',
      );
    }
    final t = Theme.of(context).textTheme;
    Widget titulo(String texto) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(
          texto,
          style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _Rejilla([
          ('${e.tomos}', e.tomos == 1 ? 'tomo' : 'tomos'),
          ('${e.series}', e.series == 1 ? 'serie' : 'series'),
          ('${e.leidos}', e.leidos == 1 ? 'leído' : 'leídos'),
          ('${e.completas}', e.completas == 1 ? 'completa' : 'completas'),
        ]),
        if (e.tomos > 0) ...[
          titulo('Lectura'),
          Barra(valor: e.leidos / e.tomos, alto: 12),
          const SizedBox(height: 8),
          Text(
            e.porLeer == 0
                ? 'Lo has leído todo.'
                : 'Has leído el ${(100 * e.leidos / e.tomos).floor()} %. '
                      'Te ${e.porLeer == 1 ? 'queda' : 'quedan'} ${e.porLeer}.',
            style: t.bodyLarge,
          ),
          titulo('Gasto'),
          Text(
            escribirPrecio(e.gastado),
            style: const TextStyle(fontFamily: letraRotulo, fontSize: 30),
          ),
          const SizedBox(height: 4),
          Text(
            e.sinPrecio == 0
                ? 'Contando todos tus tomos.'
                : 'Faltan los precios de ${e.sinPrecio} '
                      '${e.sinPrecio == 1 ? 'tomo' : 'tomos'}. Pon uno en la '
                      'ficha de un tomo y úsalo para toda la serie.',
            style: t.bodyLarge,
          ),
        ],
        titulo('Mes a mes'),
        if (e.hayMeses)
          _Meses(meses: e.meses)
        else
          Text(
            'Cuando marques lo que compras y lo que lees, aquí verás tu ritmo.',
            style: t.bodyLarge,
          ),
        if (e.editoriales.isNotEmpty) ...[
          titulo('Editoriales'),
          for (final MapEntry(key: nombre, value: n) in e.editoriales.take(6))
            _Editorial(
              nombre: nombre,
              tomos: n,
              parte: n / e.editoriales.first.value,
            ),
        ],
        if (e.episodios > 0 || e.pelis > 0) ...[
          titulo('Anime'),
          _Rejilla([
            ('${e.episodios}', e.episodios == 1 ? 'episodio' : 'episodios'),
            ('${(e.episodios * 24 / 60).round()}', 'horas, más o menos'),
            (
              '${e.seriesVistas}',
              e.seriesVistas == 1 ? 'serie acabada' : 'series acabadas',
            ),
            ('${e.pelis}', e.pelis == 1 ? 'peli' : 'pelis'),
          ]),
        ],
      ],
    );
  }
}

class _Rejilla extends StatelessWidget {
  const _Rejilla(this.datos);

  final List<(String, String)> datos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return LayoutBuilder(
      builder: (context, medidas) {
        final ancho = (medidas.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (numero, que) in datos)
              MergeSemantics(
                child: Container(
                  width: ancho,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: t.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: t.colorScheme.outline.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        child: Text(
                          numero,
                          style: const TextStyle(
                            fontFamily: letraRotulo,
                            fontSize: 30,
                          ),
                        ),
                      ),
                      Text(
                        que,
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Dos barras por mes. Al tocar uno, dice sus números.
class _Meses extends StatefulWidget {
  const _Meses({required this.meses});

  final List<Mes> meses;

  @override
  State<_Meses> createState() => _MesesState();
}

class _MesesState extends State<_Meses> {
  static const _alto = 130.0;

  late int _elegido = widget.meses.length - 1;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final oscuro = t.brightness == Brightness.dark;
    final compras = oscuro ? const Color(0xFFE5503B) : bermellon;
    final lecturas = oscuro ? const Color(0xFF3987E5) : const Color(0xFF2A78C8);
    final tope = widget.meses.fold(
      1,
      (n, m) => max(n, max(m.comprados, m.leidos)),
    );
    final m = widget.meses[_elegido];
    Widget barra(int n, Color color) => Expanded(
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: n / tope),
        duration: Duration(milliseconds: sinMovimiento(context) ? 0 : 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Container(
          height: n == 0 ? 0 : max(3, _alto * v),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ),
    );
    Widget leyenda(Color color, String texto) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(texto, style: t.textTheme.bodyMedium),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 18,
          runSpacing: 4,
          children: [
            leyenda(compras, 'Comprados'),
            leyenda(lecturas, 'Leídos'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, m) in widget.meses.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == _elegido,
                  label: _frase(m),
                  excludeSemantics: true,
                  onTap: () => setState(() => _elegido = i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _elegido = i),
                    child: Column(
                      children: [
                        Container(
                          height: _alto,
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          alignment: Alignment.bottomCenter,
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: t.colorScheme.outline.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              barra(m.comprados, compras),
                              const SizedBox(width: 2),
                              barra(m.leidos, lecturas),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            mesYAnio(m.mes).characters.first,
                            style: t.textTheme.bodySmall?.copyWith(
                              fontWeight: i == _elegido
                                  ? FontWeight.w900
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('${_frase(m)}.', style: t.textTheme.bodyLarge),
      ],
    );
  }

  static String _frase(Mes m) =>
      '${mesYAnio(m.mes)}: ${m.comprados} '
      '${m.comprados == 1 ? 'comprado' : 'comprados'} y ${m.leidos} '
      '${m.leidos == 1 ? 'leído' : 'leídos'}';
}

class _Editorial extends StatelessWidget {
  const _Editorial({
    required this.nombre,
    required this.tomos,
    required this.parte,
  });

  final String nombre;
  final int tomos;
  final double parte;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(nombre, style: t.bodyLarge)),
                Text(
                  '$tomos',
                  style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FractionallySizedBox(
              widthFactor: max(0.02, parte),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
