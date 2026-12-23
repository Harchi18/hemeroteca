import 'package:material_ui/material_ui.dart';

import '../datos/fotos.dart';
import '../tema.dart';

/// Pregunta de dónde sacar la foto y la trae ya guardada. Null si no hay.
Future<String?> pedirFoto(BuildContext context) async {
  final origen = await showModalBottomSheet<OrigenFoto>(
    context: context,
    showDragHandle: true,
    builder: (hoja) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (origen, icono, titulo, detalle) in const [
            (
              OrigenFoto.escaner,
              Icons.document_scanner_outlined,
              'Hacer una foto recortada',
              'Busca los bordes de la portada y la endereza.',
            ),
            (
              OrigenFoto.camara,
              Icons.photo_camera_outlined,
              'Hacer una foto normal',
              'Por si la otra no funciona en tu móvil.',
            ),
            (
              OrigenFoto.galeria,
              Icons.photo_library_outlined,
              'Elegir de la galería',
              null,
            ),
          ])
            ListTile(
              leading: Icon(icono),
              title: Text(titulo),
              subtitle: detalle == null ? null : Text(detalle),
              onTap: () => Navigator.pop(hoja, origen),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text('Tus fotos se quedan en este móvil.'),
          ),
        ],
      ),
    ),
  );
  if (origen == null) return null;
  try {
    return await Fotos.traer(origen);
  } catch (_) {
    if (context.mounted) {
      avisar(
        context,
        origen == OrigenFoto.escaner
            ? 'Este móvil no puede recortarla. Prueba con la foto normal.'
            : 'No he podido traer la foto',
      );
    }
    return null;
  }
}
