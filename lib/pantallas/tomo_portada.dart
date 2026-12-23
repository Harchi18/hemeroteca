import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import 'efectos.dart';
import 'portada.dart';

const _gris = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

/// Un tomo en la cuadrícula de su serie: su portada a color si lo tienes, en
/// gris y apagada si te falta.
class TomoPortada extends StatelessWidget {
  const TomoPortada({
    super.key,
    required this.numero,
    required this.titulo,
    required this.portada,
    required this.tengo,
    required this.leido,
    required this.busco,
    required this.ancho,
    this.vuelo,
    this.respaldo,
    required this.alTocar,
    this.alMantener,
    this.sale,
    this.sello = true,
    this.retraso = Duration.zero,
  });

  final int numero;
  final String titulo;
  final String? portada;
  final String? respaldo;
  final bool tengo;
  final bool leido;
  final bool busco;
  final double ancho;
  final String? vuelo;
  final VoidCallback alTocar;
  final VoidCallback? alMantener;

  /// Cuándo sale, si aún no ha salido: «8 ene».
  final String? sale;

  /// Con muchos a la vez, los sellos sobran.
  final bool sello;

  /// Para marcar muchos en cascada.
  final Duration retraso;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final dura = Duration(milliseconds: sinMovimiento(context) ? 0 : 320);
    final cara = Portada(
      titulo: titulo,
      cartel: portada,
      respaldo: respaldo,
      texto: portada == null ? '' : '$numero',
      ancho: ancho,
      vuelo: vuelo,
    );
    final alMantener = this.alMantener;
    final mantener = alMantener == null
        ? null
        : () {
            HapticFeedback.mediumImpact();
            alMantener();
          };
    final espera = sinMovimiento(context) ? 0 : retraso.inMilliseconds;

    return Semantics(
      button: true,
      label:
          'Tomo $numero, ${tengo ? 'lo tienes' : 'te falta'}'
          '${leido ? ', leído' : ''}${busco ? ', lo buscas' : ''}'
          '${sale == null ? '' : ', sale el $sale'}',
      excludeSemantics: true,
      onTap: alTocar,
      onLongPress: mantener,
      child: SelloAlMarcar(
        marcado: tengo && sello,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Apagada debajo y a color encima: al marcarla, se enciende.
            Opacity(
              opacity: 0.38,
              child: ColorFiltered(
                colorFilter: _gris,
                child: Portada(
                  titulo: titulo,
                  cartel: portada,
                  respaldo: respaldo,
                  texto: portada == null ? '' : '$numero',
                  ancho: ancho,
                ),
              ),
            ),
            AnimatedOpacity(
              opacity: tengo ? 1 : 0,
              duration: dura + Duration(milliseconds: espera),
              curve: Interval(
                espera / (espera + 320),
                1,
                curve: Curves.easeOut,
              ),
              child: cara,
            ),
            if (!tengo)
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: esquema.outline),
                ),
              ),
            if (portada == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: FittedBox(
                    child: Text(
                      '$numero',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontFamily: letraRotulo,
                        fontSize: 30,
                        color: tengo ? tinta : esquema.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              )
            else
              Positioned(
                left: 0,
                bottom: 0,
                child: _Pestana(
                  child: Text(
                    '$numero',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontFamily: letraRotulo,
                      fontSize: 15,
                      height: 1.2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (sale case final sale? when !tengo)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: ColoredBox(
                  color: bermellon,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      sale,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 4,
              top: 4,
              child: AnimatedScale(
                scale: leido || busco ? 1 : 0,
                duration: dura,
                curve: Curves.easeOutBack,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: leido ? tinta : bermellon,
                  child: Icon(
                    leido ? Icons.done_all : Icons.bookmark,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: alTocar,
                onLongPress: mantener,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La cuadrícula de los tomos de una serie. Va dentro de una vista con
/// `slivers`: con cien tomos, solo se montan los que se ven.
class RejillaTomos extends StatelessWidget {
  const RejillaTomos({super.key, required this.cuantos, required this.tomo});

  final int cuantos;
  final Widget Function(int i, double ancho) tomo;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, medidas) {
      const hueco = 10.0;
      final libre = medidas.crossAxisExtent;
      final columnas = (libre / 92).floor().clamp(3, 10);
      final ancho = (libre - hueco * (columnas - 1)) / columnas;
      return SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columnas,
          crossAxisSpacing: hueco,
          mainAxisSpacing: hueco,
          childAspectRatio: 2 / 3,
        ),
        itemCount: cuantos,
        itemBuilder: (_, i) => tomo(i, ancho),
      );
    },
  );
}

/// La etiqueta del número, como la del lomo de un tomo.
class _Pestana extends StatelessWidget {
  const _Pestana({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: const BoxDecoration(
      color: tinta,
      borderRadius: BorderRadius.only(
        topRight: Radius.circular(6),
        bottomLeft: Radius.circular(6),
      ),
    ),
    child: child,
  );
}
