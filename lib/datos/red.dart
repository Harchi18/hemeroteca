import 'dart:convert';

import 'package:http/http.dart' as http;

/// Las bases de datos piden que cada app diga quién es y dónde encontrarla.
const agente = 'Hemeroteca/1.2 (+https://github.com/Harchi18/hemeroteca)';

class ErrorBusqueda implements Exception {
  const ErrorBusqueda(this.mensaje, {this.sinRed = false});

  final bool sinRed;

  /// Listo para enseñarlo en pantalla.
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Pide un JSON a [fuente]. Si algo falla, siempre es un [ErrorBusqueda].
Future<Map<String, dynamic>> pedirJson(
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
    throw ErrorBusqueda('No hay conexión con $fuente', sinRed: true);
  }
  if (r.statusCode == 401) {
    throw ErrorBusqueda('$fuente no acepta la clave. Revísala en Ajustes.');
  }
  if (r.statusCode == 429 || r.statusCode == 503) {
    throw ErrorBusqueda('$fuente está ocupada. Prueba en unos segundos.');
  }
  if (r.statusCode != 200) {
    throw ErrorBusqueda('$fuente ha respondido con un error (${r.statusCode})');
  }
  try {
    return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    throw ErrorBusqueda('$fuente ha respondido algo que no entiendo');
  }
}
