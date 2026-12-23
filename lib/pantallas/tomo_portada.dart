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
    required this.vuelo,
    required this.alTocar,
    required this.alMantener,
  });

  final int numero;
  final String titulo;
  final String? portada;
  final bool tengo;
  final bool leido;
  final bool busco;
  final double ancho;
  final String vuelo;
  final VoidCallback alTocar;
  final VoidCallback alMantener;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final dura = Duration(milliseconds: sinMovimiento(context) ? 0 : 320);
    final cara = Portada(
      titulo: titulo,
      cartel: portada,
      texto: portada == null ? '' : '$numero',
      ancho: ancho,
      vuelo: vuelo,
    );
    void mantener() {
      HapticFeedback.mediumImpact();
      alMantener();
    }

    return Semantics(
      button: true,
      label:
          'Tomo $numero, ${tengo ? 'lo tienes' : 'te falta'}'
          '${leido ? ', leído' : ''}${busco ? ', lo buscas' : ''}',
      excludeSemantics: true,
      onTap: alTocar,
      onLongPress: mantener,
      child: SelloAlMarcar(
        marcado: tengo,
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
                  texto: portada == null ? '' : '$numero',
                  ancho: ancho,
                ),
              ),
            ),
            AnimatedOpacity(
              opacity: tengo ? 1 : 0,
              duration: dura,
              curve: Curves.easeOut,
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
