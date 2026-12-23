import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

enum OrigenFoto {
  /// La cámara de Google, que recorta y endereza la portada sola. En algunos
  /// móviles no está.
  escaner,
  camara,
  galeria,
}

/// Las portadas que fotografía el usuario. Se quedan en este móvil: en los
/// datos solo se guarda `foto:nombre.jpg`.
class Fotos {
  static const _prefijo = 'foto:';

  static Directory? _carpeta;

  /// Hay que llamarlo al arrancar: luego se piden mientras se pinta.
  static Future<void> preparar() async {
    try {
      final base = await getApplicationDocumentsDirectory();
      _carpeta = await Directory('${base.path}/portadas')
          .create(recursive: true);
    } catch (_) {
      // Sin carpeta no hay fotos, pero la app funciona.
    }
  }

  /// El archivo de una portada, o null si no es una foto o no está aquí.
  static File? archivo(String? portada) {
    final carpeta = _carpeta;
    if (portada == null || !portada.startsWith(_prefijo) || carpeta == null) {
      return null;
    }
    final nombre = portada.substring(_prefijo.length);
    // Una copia pegada no puede apuntar a otra carpeta.
    if (!RegExp(r'^\w+\.jpg$').hasMatch(nombre)) return null;
    final f = File('${carpeta.path}/$nombre');
    return f.existsSync() ? f : null;
  }

  /// Null si el usuario se echa atrás.
  static Future<String?> traer(OrigenFoto origen) async {
    final ruta = origen == OrigenFoto.escaner
        ? await _escanear()
        : (await ImagePicker().pickImage(
            source: origen == OrigenFoto.camara
                ? ImageSource.camera
                : ImageSource.gallery,
          ))?.path;
    return ruta == null ? null : await _guardar(ruta);
  }

  static Future<String?> _escanear() async {
    final escaner = DocumentScanner(
      options: DocumentScannerOptions(mode: ScannerMode.base),
    );
    try {
      return (await escaner.scanDocument()).images?.firstOrNull;
    } on PlatformException catch (e) {
      if ('${e.code} ${e.message}'.toLowerCase().contains('cancel')) {
        return null;
      }
      rethrow;
    } finally {
      await escaner.close();
    }
  }

  static Future<String?> _guardar(String origen) async {
    final carpeta = _carpeta;
    if (carpeta == null) return null;
    final ruta = origen.startsWith('file:')
        ? Uri.parse(origen).toFilePath()
        : origen;
    final bytes = await compute(_encoger, await File(ruta).readAsBytes());
    if (bytes == null) return null;
    final nombre = '${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File('${carpeta.path}/$nombre').writeAsBytes(bytes, flush: true);
    return '$_prefijo$nombre';
  }

  static void borrar(String? portada) {
    try {
      archivo(portada)?.deleteSync();
    } catch (_) {
      // Ocupar unos KB de más no es grave.
    }
  }
}

/// Una foto son varios megas; una portada, con 900 píxeles de ancho va sobrada.
Uint8List? _encoger(Uint8List bytes) {
  final foto = img.decodeImage(bytes);
  if (foto == null) return null;
  final derecha = img.bakeOrientation(foto);
  final pequena = derecha.width > 900
      ? img.copyResize(
          derecha,
          width: 900,
          interpolation: img.Interpolation.average,
        )
      : derecha;
  return img.encodeJpg(pequena, quality: 84);
}
