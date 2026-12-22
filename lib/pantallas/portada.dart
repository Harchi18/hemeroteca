import 'package:material_ui/material_ui.dart';

import '../datos/imagen_guardada.dart';
import '../tema.dart';

/// La carátula o, si no hay (o no hay red), un papel de su color con la
/// inicial.
class Portada extends StatelessWidget {
  const Portada({
    super.key,
    required this.titulo,
    required this.cartel,
    required this.ancho,
  });

  final String titulo;
  final String? cartel;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final papel = ColoredBox(
      color: papelDe(titulo),
      child: Center(
        child: Text(
          titulo.isEmpty ? '' : titulo.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: tinta,
            fontSize: ancho * 0.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
    final url = direccionCaratula(cartel);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: ancho,
          height: ancho * 1.5,
          child: url == null
              ? papel
              : Image(
                  image: ResizeImage(
                    ImagenGuardada(url),
                    width: (ancho * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  ),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => papel,
                  frameBuilder: (_, imagen, cuadro, yaEstaba) =>
                      yaEstaba || cuadro != null ? imagen : papel,
                ),
        ),
      ),
    );
  }
}
