import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import 'portada.dart';

/// Quien ha pedido a Android menos movimiento no ve ninguna de estas cosas.
bool sinMovimiento(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// Un número que rueda: el viejo sale por arriba y el nuevo entra por abajo.
class NumeroRodante extends StatelessWidget {
  const NumeroRodante(this.numero, {super.key, required this.estilo});

  final int numero;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSwitcher(
      duration: sinMovimiento(context)
          ? Duration.zero
          : const Duration(milliseconds: 340),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (hijo, a) {
        final entra = hijo.key == ValueKey(numero);
        return SlideTransition(
          position: Tween(
            begin: Offset(0, entra ? 1.1 : -1.1),
            end: Offset.zero,
          ).animate(a),
          child: hijo,
        );
      },
      layoutBuilder: (actual, anteriores) => Stack(
        alignment: Alignment.centerRight,
        children: [
          for (final a in anteriores) Positioned(right: 0, child: a),
          ?actual,
        ],
      ),
      child: Text(
        '$numero',
        key: ValueKey(numero),
        style: estilo,
        maxLines: 1,
        softWrap: false,
      ),
    ),
  );
}

/// El sello de tinta con el que se da algo por hecho. [golpe] va de 0 a 1:
/// cae grande, aplasta la tinta y se queda.
class Sello extends StatelessWidget {
  const Sello({super.key, required this.golpe, this.tamano = 72});

  final Animation<double> golpe;
  final double tamano;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: golpe,
        builder: (_, _) => CustomPaint(
          size: Size.square(tamano),
          painter: _PinturaSello(golpe.value),
        ),
      ),
    ),
  );
}

class _PinturaSello extends CustomPainter {
  const _PinturaSello(this.t);

  final double t;

  /// En qué momento toca el papel.
  static const contacto = 0.26;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final centro = size.center(Offset.zero);
    final r = size.width / 2;
    final cae = (t / contacto).clamp(0.0, 1.0);
    final posado = ((t - contacto) / (1 - contacto)).clamp(0.0, 1.0);
    final seVa = ((t - 0.78) / 0.22).clamp(0.0, 1.0);

    // Salpicaduras de tinta al chocar.
    if (posado > 0) {
      final azar = Random(7);
      final vuelo = Curves.easeOutCubic.transform(posado);
      final gota = Paint()
        ..color = bermellon.withValues(alpha: (1 - posado) * 0.9);
      for (var i = 0; i < 14; i++) {
        final angulo = i / 14 * 2 * pi + azar.nextDouble() * 0.4;
        final lejos = r * (0.95 + vuelo * (0.25 + azar.nextDouble() * 0.6));
        canvas.drawCircle(
          centro + Offset(cos(angulo), sin(angulo)) * lejos,
          r * (0.03 + azar.nextDouble() * 0.06) * (1 - posado * 0.5),
          gota,
        );
      }
    }

    // Cae desde arriba y, al tocar, rebota un pelo.
    final escala = cae < 1
        ? 1.7 - 0.7 * Curves.easeInCubic.transform(cae)
        : 1 - 0.12 * sin(min(posado * 4, 1) * pi) + 0.25 * seVa;
    canvas
      ..save()
      ..translate(centro.dx, centro.dy)
      ..rotate(-0.21)
      ..scale(escala);
    final alfa = (cae < 1 ? cae : 1.0) * (1 - seVa);
    final tintaRoja = Paint()..color = bermellon.withValues(alpha: alfa);
    canvas.drawCircle(Offset.zero, r * 0.94, tintaRoja);
    final hueco = Paint()
      ..color = Colors.white.withValues(alpha: alfa)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawCircle(Offset.zero, r * 0.78, hueco..strokeWidth = r * 0.05)
      ..drawPath(
        Path()
          ..moveTo(-r * 0.36, r * 0.02)
          ..lineTo(-r * 0.08, r * 0.3)
          ..lineTo(r * 0.4, -r * 0.28),
        hueco..strokeWidth = r * 0.2,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PinturaSello antes) => antes.t != t;
}

/// Las líneas de velocidad del manga: cuñas de tinta que apuntan al centro.
/// Se redibujan a saltos, doce veces por segundo, como en la animación a mano.
class LineasDeVelocidad extends CustomPainter {
  const LineasDeVelocidad({
    required this.t,
    required this.color,
    required this.hueco,
  });

  /// Segundos desde que empezó.
  final double t;
  final Color color;

  /// Radio libre en el centro, en píxeles.
  final double hueco;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final fuera = size.longestSide;
    final azar = Random((t * 12).floor());
    final pintura = Paint()..color = color;
    const cuantas = 84;
    final trazo = Path();
    for (var i = 0; i < cuantas; i++) {
      final angulo = (i + azar.nextDouble() * 0.9) / cuantas * 2 * pi;
      final grosor = 0.004 + azar.nextDouble() * azar.nextDouble() * 0.05;
      final dentro = hueco * (1 + azar.nextDouble() * 0.55);
      Offset en(double a, double r) => centro + Offset(cos(a), sin(a)) * r;
      final punta = en(angulo, dentro);
      final a = en(angulo - grosor, fuera);
      final b = en(angulo + grosor, fuera);
      trazo
        ..moveTo(punta.dx, punta.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
    }
    canvas.drawPath(trazo, pintura);
  }

  @override
  bool shouldRepaint(LineasDeVelocidad antes) =>
      (antes.t * 12).floor() != (t * 12).floor() ||
      antes.hueco != hueco ||
      antes.color != color;
}

/// La viñeta a toda página para los momentos grandes: completar una serie o
/// acabar un anime. Se va sola, o antes si la tocas. Devuelve false si no la
/// enseña porque se ha pedido menos movimiento.
bool celebrar(
  BuildContext context, {
  required String lema,
  required String titulo,
  required String? cartel,
}) {
  HapticFeedback.heavyImpact();
  if (sinMovimiento(context)) return false;
  late final OverlayEntry capa;
  capa = OverlayEntry(
    builder: (_) => _Vineta(
      lema: lema,
      titulo: titulo,
      cartel: cartel,
      alAcabar: () => capa.remove(),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(capa);
  return true;
}

class _Vineta extends StatefulWidget {
  const _Vineta({
    required this.lema,
    required this.titulo,
    required this.cartel,
    required this.alAcabar,
  });

  final String lema;
  final String titulo;
  final String? cartel;
  final VoidCallback alAcabar;

  @override
  State<_Vineta> createState() => _VinetaState();
}

class _VinetaState extends State<_Vineta> with SingleTickerProviderStateMixin {
  late final _reloj = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    // Con un oyente y no esperando a `forward`: al saltarla, esa espera se
    // cancela y la viñeta se quedaría encima, invisible, comiéndose los toques.
    _reloj
      ..addStatusListener((e) {
        if (e == AnimationStatus.completed) widget.alAcabar();
      })
      ..forward();
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  /// Un toque la despide ya, sin cortarla de golpe.
  void _saltar() {
    if (_reloj.value < 0.88) _reloj.forward(from: 0.88);
  }

  double _tramo(double desde, double hasta, [Curve curva = Curves.linear]) =>
      curva.transform(
        ((_reloj.value - desde) / (hasta - desde)).clamp(0.0, 1.0),
      );

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: '${widget.titulo}. ${widget.lema}',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _saltar,
      child: LayoutBuilder(
        builder: (context, medidas) {
          final ancho = min(medidas.maxWidth * 0.5, medidas.maxHeight * 0.26);
          final portada = RepaintBoundary(
            child: Portada(
              titulo: widget.titulo,
              cartel: widget.cartel,
              ancho: ancho,
            ),
          );
          return AnimatedBuilder(
            animation: _reloj,
            builder: (context, _) => _pintar(medidas.biggest, ancho, portada),
          );
        },
      ),
    ),
  );

  Widget _pintar(Size size, double ancho, Widget portada) {
    final entra = _tramo(0, 0.1, Curves.easeOut);
    final sale = _tramo(0.88, 1, Curves.easeIn);
    final golpe = _tramo(0.02, 0.2, Curves.easeOutBack);
    final letras = _tramo(0.16, 0.3, Curves.easeOutBack);
    // El impacto sacude la viñeta un instante.
    final sacudida = (1 - _tramo(0.16, 0.3)) * (_reloj.value > 0.16 ? 1 : 0);
    final temblor = Offset(
      sin(_reloj.value * 170) * 7 * sacudida,
      cos(_reloj.value * 210) * 5 * sacudida,
    );
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return Opacity(
      opacity: entra * (1 - sale),
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          ColoredBox(color: oscuro ? tinta : Colors.white),
          CustomPaint(
            painter: LineasDeVelocidad(
              t: _reloj.value * 2.4,
              color: oscuro ? const Color(0xFFE9E9EE) : tinta,
              hueco: ancho * (0.95 + 0.9 * (1 - golpe) + sale * 0.8),
            ),
          ),
          Transform.translate(
            offset: temblor,
            child: Center(
              child: Transform.rotate(
                angle: -0.05 * golpe,
                child: Transform.scale(
                  scale: max(0.0, 0.35 + 0.65 * golpe) + sale * 0.12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: oscuro ? tinta : Colors.white,
                      border: Border.all(
                        color: oscuro ? const Color(0xFFE9E9EE) : tinta,
                        width: 5,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: portada,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: size.height / 2 + ancho * 0.62,
            child: Transform.translate(
              offset: temblor * 1.6,
              child: Transform.rotate(
                angle: -0.09,
                child: Transform.scale(
                  scale: 2.4 - 1.4 * letras,
                  child: Opacity(
                    opacity: letras.clamp(0.0, 1.0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _Grito(widget.lema),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Letras rojas con borde de tinta y reborde blanco, como una onomatopeya.
class _Grito extends StatelessWidget {
  const _Grito(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    TextStyle estilo(Paint? borde) => TextStyle(
      fontFamily: letraRotulo,
      fontSize: 60,
      height: 1.1,
      decoration: TextDecoration.none,
      color: borde == null ? bermellon : null,
      foreground: borde,
    );
    Paint borde(Color c, double ancho) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = ancho;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Stack(
        children: [
          for (final b in [borde(tinta, 20), borde(Colors.white, 12), null])
            Text(texto, textScaler: TextScaler.noScaling, style: estilo(b)),
        ],
      ),
    );
  }
}

/// La carátula, desenfocada y muy suave, detrás de la cabecera de una ficha.
class FondoPortada extends StatelessWidget {
  const FondoPortada({super.key, required this.cartel});

  final String? cartel;

  @override
  Widget build(BuildContext context) {
    final imagen = imagenDePortada(cartel, ancho: 48);
    if (imagen == null) return const SizedBox.shrink();
    final fondo = Theme.of(context).colorScheme.surface;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox(
            height: 320,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(
                  child: ImageFiltered(
                    imageFilter: desenfoque,
                    child: Image(
                      image: imagen,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                // Bastante fondo encima para que el texto se lea siempre.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.35, 1],
                      colors: [
                        fondo.withValues(alpha: 0.62),
                        fondo.withValues(alpha: 0.88),
                        fondo,
                      ],
                    ),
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

/// Deja caer un sello sobre [child] justo cuando [marcado] pasa a cierto.
class SelloAlMarcar extends StatelessWidget {
  const SelloAlMarcar({super.key, required this.marcado, required this.child});

  final bool marcado;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SelloAlCambiar(valor: marcado ? 1 : 0, child: child);
}

/// Deja caer un sello sobre [child] cada vez que [valor] sube.
class SelloAlCambiar extends StatefulWidget {
  const SelloAlCambiar({super.key, required this.valor, required this.child});

  final int valor;
  final Widget child;

  @override
  State<SelloAlCambiar> createState() => _SelloAlCambiarState();
}

class _SelloAlCambiarState extends State<SelloAlCambiar>
    with SingleTickerProviderStateMixin {
  late final _golpe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(SelloAlCambiar antes) {
    super.didUpdateWidget(antes);
    if (widget.valor > antes.valor) {
      HapticFeedback.mediumImpact();
      if (!sinMovimiento(context)) _golpe.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _golpe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      widget.child,
      Positioned.fill(
        child: OverflowBox(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Sello(golpe: _golpe, tamano: 56),
        ),
      ),
    ],
  );
}

/// Cuánto llevas, de 0 a 1.
class Barra extends StatelessWidget {
  const Barra({super.key, required this.valor, this.alto = 6});

  final double valor;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(alto / 2),
        child: SizedBox(
          height: alto,
          width: double.infinity,
          child: ColoredBox(
            color: esquema.outline.withValues(alpha: 0.25),
            child: TweenAnimationBuilder(
              tween: Tween<double>(end: valor.clamp(0, 1)),
              duration: Duration(
                milliseconds: sinMovimiento(context) ? 0 : 500,
              ),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: ColoredBox(color: esquema.primary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un botón de marcar cuyo icono bota al cambiar.
class BotonMarca extends StatelessWidget {
  const BotonMarca({
    super.key,
    required this.ayuda,
    required this.marcado,
    required this.icono,
    required this.iconoMarcado,
    required this.alPulsar,
  });

  final String ayuda;
  final bool marcado;
  final IconData icono;
  final IconData iconoMarcado;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: ayuda,
    isSelected: marcado,
    color: marcado ? Theme.of(context).colorScheme.primary : null,
    onPressed: alPulsar,
    icon: AnimatedSwitcher(
      duration: sinMovimiento(context)
          ? Duration.zero
          : const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: const Threshold(0.9),
      transitionBuilder: (hijo, a) => ScaleTransition(scale: a, child: hijo),
      child: Icon(
        marcado ? iconoMarcado : icono,
        key: ValueKey(marcado),
        size: 28,
      ),
    ),
  );
}

/// Una ficha con su carátula desenfocada arriba, que sube al deslizar.
class PaginaConFondo extends StatefulWidget {
  const PaginaConFondo({
    super.key,
    required this.cartel,
    required this.acciones,
    required this.children,
    this.titulo,
    this.rejilla,
    this.pie = const [],
  });

  /// Una cuadrícula larga entre [children] y [pie], que se monta por partes.
  final Widget? rejilla;
  final List<Widget> pie;
  final String? cartel;
  final Widget? titulo;
  final List<Widget> acciones;
  final List<Widget> children;

  @override
  State<PaginaConFondo> createState() => _PaginaConFondoState();
}

class _PaginaConFondoState extends State<PaginaConFondo> {
  final _rollo = ScrollController();

  @override
  void dispose() {
    _rollo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fondo = Theme.of(context).colorScheme.surface;
    final margen = MediaQuery.paddingOf(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        // Transparente hasta que algo pasa por debajo.
        backgroundColor: WidgetStateColor.resolveWith(
          (e) => e.contains(WidgetState.scrolledUnder)
              ? fondo
              : fondo.withValues(alpha: 0),
        ),
        title: widget.titulo,
        actions: widget.acciones,
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedBuilder(
              animation: _rollo,
              builder: (_, fijo) => Transform.translate(
                offset: Offset(
                  0,
                  _rollo.hasClients ? -max(0.0, _rollo.offset) * 0.6 : 0,
                ),
                child: fijo,
              ),
              child: FondoPortada(cartel: widget.cartel),
            ),
          ),
          CustomScrollView(
            controller: _rollo,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  margen.top + kToolbarHeight + 4,
                  16,
                  0,
                ),
                sliver: SliverList.list(children: widget.children),
              ),
              if (widget.rejilla case final rejilla?)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: rejilla,
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, margen.bottom + 32),
                sliver: SliverList.list(children: widget.pie),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
