import 'dart:convert';

import 'package:http/http.dart' as http;

/// Las bases de datos piden que cada app diga quién es y dónde encontrarla.
const agente = 'Hemeroteca/1.3 (+https://github.com/Harchi18/hemeroteca)';

class ErrorBusqueda implements Exception {
  const ErrorBusqueda(this.mensaje, {this.pasajero = false});

  /// Sin red o servidor ocupado: merece la pena repetirlo más tarde.
  final bool pasajero;

  /// Listo para enseñarlo en pantalla.
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Pide un texto a [fuente]. Si algo falla, siempre es un [ErrorBusqueda].
Future<String> pedirTexto(
  http.Client cliente,
  Uri uri, {
  required String fuente,
  Map<String, String> cabeceras = const {},
  Object? cuerpo,
}) async {
  final todas = {'User-Agent': agente, ...cabeceras};
  final http.Response r;
  try {
    final peticion = cuerpo == null
        ? cliente.get(uri, headers: todas)
        : cliente.post(
            uri,
            headers: {...todas, 'Content-Type': 'application/json'},
            body: jsonEncode(cuerpo),
          );
    r = await peticion.timeout(const Duration(seconds: 10));
  } catch (_) {
    throw ErrorBusqueda('No he podido conectar con $fuente', pasajero: true);
  }
  if (r.statusCode == 401) {
    throw ErrorBusqueda('$fuente no acepta la clave. Revísala en Ajustes.');
  }
  if (r.statusCode == 429 || r.statusCode >= 500) {
    throw ErrorBusqueda(
      '$fuente está ocupada. Prueba en unos segundos.',
      pasajero: true,
    );
  }
  if (r.statusCode != 200) {
    throw ErrorBusqueda('$fuente ha respondido con un error (${r.statusCode})');
  }
  return utf8.decode(r.bodyBytes, allowMalformed: true);
}

/// Como [pedirTexto], pero ya leído como JSON.
Future<Map<String, dynamic>> pedirJson(
  http.Client cliente,
  Uri uri, {
  required String fuente,
  Map<String, String> cabeceras = const {},
  Object? cuerpo,
}) async {
  final texto = await pedirTexto(
    cliente,
    uri,
    fuente: fuente,
    cabeceras: cabeceras,
    cuerpo: cuerpo,
  );
  try {
    return jsonDecode(texto) as Map<String, dynamic>;
  } catch (_) {
    throw ErrorBusqueda('$fuente ha respondido algo que no entiendo');
  }
}
