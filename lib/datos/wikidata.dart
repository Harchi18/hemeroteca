import 'package:http/http.dart' as http;

import 'red.dart';

/// Los nombres de una misma obra en varios idiomas.
class Traduccion {
  const Traduccion({
    required this.espanol,
    required this.original,
    required this.nombres,
  });

  final String espanol;

  /// Con el que conviene buscarla fuera.
  final String original;
  final List<String> nombres;
}

/// Pregunta a Wikidata cómo se llama fuera algo escrito en español: «El viaje
/// de Chihiro» es «Spirited Away». Lo que no sea anime ni manga da igual,
/// porque después no se encontrará.
Future<List<Traduccion>> traducir(String texto, http.Client cliente) async {
  Future<Map<String, dynamic>> pedir(Map<String, String> parametros) =>
      pedirJson(
        cliente,
        Uri.https('www.wikidata.org', '/w/api.php', {
          'format': 'json',
          ...parametros,
        }),
        fuente: 'Wikidata',
      );

  final busqueda = await pedir({
    'action': 'wbsearchentities',
    'search': texto,
    'language': 'es',
    'uselang': 'es',
    'type': 'item',
    'limit': '7',
  });
  final escritos = <String, String>{};
  for (final r in busqueda['search'] as List? ?? const []) {
    if (r case {'id': final String id, 'match': {'text': final String t}}) {
      escritos[id] = t;
    }
  }
  if (escritos.isEmpty) return const [];

  final fichas = await pedir({
    'action': 'wbgetentities',
    'ids': escritos.keys.join('|'),
    'props': 'labels|aliases',
    'languages': 'en|ja',
  });
  final entidades = fichas['entities'] as Map? ?? const {};
  final lista = <Traduccion>[];
  for (final MapEntry(key: id, value: espanol) in escritos.entries) {
    final e = entidades[id];
    if (e is! Map) continue;
    final etiquetas = e['labels'] as Map? ?? const {};
    // Sin nombre japonés no es una obra japonesa.
    final ingles = (etiquetas['en'] as Map?)?['value'] as String?;
    final japones = (etiquetas['ja'] as Map?)?['value'] as String?;
    if (japones == null) continue;
    lista.add(
      Traduccion(
        espanol: espanol,
        original: ingles ?? japones,
        nombres: [
          ?ingles,
          japones,
          for (final idioma in (e['aliases'] as Map? ?? const {}).values)
            for (final alias in idioma as List)
              (alias as Map)['value'] as String,
        ],
      ),
    );
  }
  return lista;
}
