import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../datos/fotos.dart';
import '../datos/imagen_guardada.dart';
import '../modelo/portada_isbn.dart';
import '../modelo/serie.dart';
import '../tema.dart';

final desenfoque = ImageFilter.blur(sigmaX: 22, sigmaY: 22);

/// La imagen de una carátula. Todas se descodifican al mismo ancho: así, al
/// viajar de una pantalla a otra, ya está lista y no parpadea.
ImageProvider? imagenDePortada(String? cartel, {int ancho = 420}) {
  if (Fotos.archivo(cartel) case final foto?) {
    return ResizeImage(FileImage(foto), width: ancho);
  }
  final url = direccionCaratula(cartel);
  return url == null ? null : ResizeImage(ImagenGuardada(url), width: ancho);
}

/// La carátula o, si no hay (o no hay red), un papel de su color con la
/// inicial. Con el mismo [vuelo] en dos pantallas, viaja de una a otra.
class Portada extends StatelessWidget {
  const Portada({
    super.key,
    required this.titulo,
    required this.cartel,
    required this.ancho,
    this.previa,
    this.vuelo,
    this.texto,
    this.respaldo,
  });

  /// La de una serie: su primer tomo en España.
  Portada.de(Serie s, {super.key, required this.ancho, this.vuelo})
    : titulo = s.titulo,
      cartel = s.caratula,
      respaldo =
          (s.cartelMio ? s.portadaDe(1) : s.otraPortadaDe(1)) ?? s.cartel,
      previa = null,
      texto = null;

  /// La de un tomo; si no se sabe, la de su serie.
  Portada.tomo(Serie s, int n, {super.key, required this.ancho, this.vuelo})
    : titulo = s.titulo,
      cartel = s.portadaDe(n) ?? s.caratula,
      respaldo = s.otraPortadaDe(n) ?? s.caratula,
      previa = null,
      texto = null;

  final String titulo;
  final String? cartel;
  final double ancho;

  /// Una versión pequeña que ya se ha visto, para enseñarla mientras tanto.
  final String? previa;
  final String? vuelo;

  /// Lo que se lee si no hay imagen, en vez de la inicial.
  final String? texto;

  /// Otra, por si [cartel] no existe.
  final String? respaldo;

  @override
  Widget build(BuildContext context) {
    // La pequeña mide 229 píxeles de ancho.
    final cabe = ancho * MediaQuery.devicePixelRatioOf(context) <= 280;
    final mini = miniaturaDe(cartel);
    final cuadro = SizedBox(
      width: ancho,
      height: ancho * 1.5,
      child: _Lamina(
        titulo: titulo,
        cartel: cabe ? mini ?? cartel : cartel,
        previa: cabe ? previa : previa ?? mini,
        texto: texto,
        respaldo: respaldo,
      ),
    );
    return ExcludeSemantics(
      child: vuelo == null ? cuadro : Hero(tag: vuelo!, child: cuadro),
    );
  }
}

class _Lamina extends StatelessWidget {
  const _Lamina({
    required this.titulo,
    required this.cartel,
    required this.previa,
    required this.texto,
    required this.respaldo,
  });

  final String titulo;
  final String? cartel;
  final String? previa;
  final String? texto;
  final String? respaldo;

  @override
  Widget build(BuildContext context) {
    // En pleno vuelo el tamaño cambia: todo se mide en proporción.
    final hoja = ColoredBox(
      color: papelDe(titulo),
      child: FractionallySizedBox(
        widthFactor: 0.55,
        heightFactor: 0.5,
        child: FittedBox(
          child: Text(
            texto ??
                (titulo.isEmpty ? '' : titulo.characters.first.toUpperCase()),
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: tinta,
              fontFamily: letraRotulo,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
    final pequena = previa == cartel ? null : imagenDePortada(previa);
    final papel = pequena == null
        ? hoja
        : Image(
            image: pequena,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => hoja,
          );
    // Una foto hecha con otro móvil no está aquí.
    final imagen = imagenDePortada(cartel) ?? imagenDePortada(respaldo);
    final otra = respaldo == cartel ? null : imagenDePortada(respaldo);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: imagen == null
          ? papel
          : Image(
              image: imagen,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => otra == null
                  ? papel
                  : Image(
                      image: otra,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => papel,
                    ),
              frameBuilder: (_, hija, cuadro, yaEstaba) => yaEstaba
                  ? hija
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        papel,
                        AnimatedOpacity(
                          opacity: cuadro == null ? 0 : 1,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOut,
                          child: hija,
                        ),
                      ],
                    ),
            ),
    );
  }
}
