import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import 'efectos.dart';

/// Un tomo de la cuadrícula: relleno si lo tienes, hueco si te falta. Al
/// marcarlo, la tinta se extiende desde el centro.
class Tomo extends StatefulWidget {
  const Tomo({
    super.key,
    required this.numero,
    required this.titulo,
    required this.tengo,
    required this.alTocar,
    this.leido = false,
    this.alMantener,
    this.retraso = Duration.zero,
  });

  final int numero;

  /// El de la serie, que decide el color.
  final String titulo;
  final bool tengo;
  final bool leido;
  final VoidCallback alTocar;
  final VoidCallback? alMantener;

  /// Para marcar muchos en cascada.
  final Duration retraso;

  @override
  State<Tomo> createState() => _TomoState();
}

class _TomoState extends State<Tomo> with SingleTickerProviderStateMixin {
  static const _dura = 260;

  late final _tinta = AnimationController(
    vsync: this,
    value: widget.tengo ? 1 : 0,
  );

  @override
  void didUpdateWidget(Tomo antes) {
    super.didUpdateWidget(antes);
    if (antes.tengo == widget.tengo) return;
    if (sinMovimiento(context)) {
      _tinta.value = widget.tengo ? 1 : 0;
    } else if (widget.tengo) {
      final espera = widget.retraso.inMilliseconds;
      final total = espera + _dura;
      _tinta.animateTo(
        1,
        duration: Duration(milliseconds: total),
        curve: Interval(espera / total, 1, curve: Curves.easeOutCubic),
      );
    } else {
      _tinta.animateBack(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _tinta.dispose();
    super.dispose();
  }

  void _tocar() {
    HapticFeedback.selectionClick();
    widget.alTocar();
  }

  void _mantener() {
    HapticFeedback.mediumImpact();
    widget.alMantener!();
  }

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final w = widget;
    final alMantener = w.alMantener == null ? null : _mantener;
    return Semantics(
      button: true,
      label:
          'Tomo ${w.numero}, ${w.tengo ? 'lo tienes' : 'te falta'}'
          '${w.leido ? ', leído' : ''}',
      excludeSemantics: true,
      onTap: _tocar,
      onLongPress: alMantener,
      child: AnimatedBuilder(
        animation: _tinta,
        builder: (context, _) {
          final t = _tinta.value;
          final color = Color.lerp(esquema.onSurfaceVariant, tinta, t);
          return Transform.scale(
            // Un pequeño bote a mitad de camino.
            scale: 1 + 0.09 * 4 * t * (1 - t),
            child: Material(
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
                side: BorderSide(
                  color: esquema.outline.withValues(alpha: 1 - t),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                painter: _Mancha(t, papelDe(w.titulo)),
                child: InkWell(
                  onTap: _tocar,
                  onLongPress: alMantener,
                  child: SizedBox(
                    width: 52,
                    height: 68,
                    child: Stack(
                      children: [
                        Center(
                          // Con la letra muy grande, «100» se partiría en dos
                          // líneas y se leería otro tomo.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Text(
                                '${w.numero}',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontFamily: t > 0.5 ? letraRotulo : null,
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 3,
                          bottom: 3,
                          child: AnimatedScale(
                            scale: w.leido ? 1 : 0,
                            duration: Duration(
                              milliseconds: sinMovimiento(context) ? 0 : 220,
                            ),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              Icons.done_all,
                              size: 16,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Mancha extends CustomPainter {
  const _Mancha(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final diagonal = Offset(size.width, size.height).distance / 2;
    canvas.drawCircle(
      size.center(Offset.zero),
      diagonal * t,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Mancha antes) => antes.t != t || antes.color != color;
}
