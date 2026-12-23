import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'red.dart';

/// Una imagen de internet que se queda en el móvil: en una tienda sin
/// cobertura las carátulas tienen que seguir ahí.
@immutable
class ImagenGuardada extends ImageProvider<ImagenGuardada> {
  const ImagenGuardada(this.url);

  final String url;

  /// En las pruebas no hay red: aquí se ponen las imágenes a mano.
  @visibleForTesting
  static final deMentira = <String, Uint8List>{};

  static Future<Directory?>? _carpeta;
  static final _enCurso = <String, Future<Uint8List>>{};

  /// Las que no existen: no se vuelve a preguntar hasta abrir la app otra vez.
  static final _noEstan = <String>{};

  /// Buscar llena la carpeta de carátulas que no se vuelven a ver.
  static const _maximo = 1500;

  static Future<Directory?> _abrirCarpeta() async {
    try {
      final base = await getApplicationCacheDirectory();
      final carpeta = await Directory('${base.path}/caratulas')
          .create(recursive: true);
      final archivos = carpeta.listSync().whereType<File>().toList();
      if (archivos.length > _maximo) {
        archivos.sort(
          (a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()),
        );
        for (final a in archivos.take(archivos.length - _maximo ~/ 2)) {
          a.deleteSync();
        }
      }
      return carpeta;
    } catch (_) {
      return null; // Sin dónde guardar, se descarga cada vez.
    }
  }

  @override
  Future<ImagenGuardada> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ImagenGuardada key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _cargar(key, decode),
    scale: 1,
    debugLabel: key.url,
  );

  static Future<ui.Codec> _cargar(
    ImagenGuardada clave,
    ImageDecoderCallback decode,
  ) async {
    final falsa = deMentira[clave.url];
    if (falsa != null) {
      return decode(await ui.ImmutableBuffer.fromUint8List(falsa));
    }
    File? archivo;
    try {
      final carpeta = await (_carpeta ??= _abrirCarpeta());
      if (carpeta != null) {
        // Sin la firma, que cambia cada vez y no cabe en el nombre de un archivo.
        final nombre = clave.url
            .split('?')
            .first
            .replaceAll(RegExp('[^A-Za-z0-9.]+'), '_');
        archivo = File('${carpeta.path}/$nombre');
      }
      final bytes = archivo != null && archivo.existsSync()
          ? await archivo.readAsBytes()
          : await (_enCurso[clave.url] ??= _descargar(clave.url, archivo)
              ..whenComplete(() => _enCurso.remove(clave.url)).ignore());
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (_) {
      // Un archivo a medias no puede quedarse ahí para siempre.
      if (archivo != null && archivo.existsSync()) archivo.deleteSync();
      // Y que lo vuelva a intentar la próxima vez que se pinte.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(clave));
      rethrow;
    }
  }

  /// Una serie puede tener más de cien tomos: de seis en seis, y primero lo
  /// último que se ha pedido, que es lo que se está viendo.
  static const _aLaVez = 6;
  static int _bajando = 0;
  static final _cola = <Completer<void>>[];

  static Future<Uint8List> _descargar(String url, File? archivo) async {
    if (_noEstan.contains(url)) throw HttpException('No existe $url');
    while (_bajando >= _aLaVez) {
      final turno = Completer<void>();
      _cola.add(turno);
      await turno.future;
    }
    _bajando++;
    try {
      for (var intento = 1; ; intento++) {
        try {
          return await _bajar(url, archivo);
        } catch (_) {
          if (intento == 3 || _noEstan.contains(url)) rethrow;
          await Future<void>.delayed(Duration(seconds: intento));
        }
      }
    } finally {
      _bajando--;
      if (_cola.isNotEmpty) _cola.removeLast().complete();
    }
  }

  static Future<Uint8List> _bajar(String url, File? archivo) async {
    final r = await http
        .get(Uri.parse(url), headers: const {'User-Agent': agente})
        .timeout(const Duration(seconds: 20));
    if (r.statusCode == 404) _noEstan.add(url);
    if (r.statusCode != 200 || r.bodyBytes.isEmpty) {
      throw HttpException('Imagen no disponible (${r.statusCode})');
    }
    if (archivo != null) {
      final nuevo = File('${archivo.path}.nuevo');
      await nuevo.writeAsBytes(r.bodyBytes);
      await nuevo.rename(archivo.path);
    }
    return r.bodyBytes;
  }

  @override
  bool operator ==(Object other) => other is ImagenGuardada && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// La dirección completa de una carátula, o null si no es de una de las
/// fuentes conocidas: una copia pegada podría traer cualquier cosa.
String? direccionCaratula(String? cartel) {
  if (cartel == null) return null;
  if (cartel.startsWith('/')) return 'https://image.tmdb.org/t/p/w342$cartel';
  final uri = Uri.tryParse(cartel);
  if (uri == null || uri.scheme != 'https') return null;
  const fuentes = [
    'mangaupdates.com',
    'kitsu.app',
    'kitsu.io',
    'casadellibro.com',
  ];
  final buena =
      fuentes.any((f) => uri.host == f || uri.host.endsWith('.$f')) ||
      // Donde guarda Kitsu las de los animes más nuevos.
      (uri.host.startsWith('kitsu-production-media.') &&
          uri.host.endsWith('.backblazeb2.com'));
  return buena ? cartel : null;
}
