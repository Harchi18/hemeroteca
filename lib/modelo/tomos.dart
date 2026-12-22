const maximoTomo = 999;

/// Convierte «1-14, 16» en {1, ..., 14, 16}. Vale el 0, que alguna serie lo
/// tiene. Lanza [FormatException] si no se
/// entiende, para que la pantalla pueda avisar en vez de guardar algo raro.
Set<int> leerTomos(String texto) {
  final resultado = <int>{};
  for (final trozo in texto.split(',')) {
    final limpio = trozo.trim();
    if (limpio.isEmpty) continue;
    final partes = RegExp(r'^(\d{1,6})(?:\s*-\s*(\d{1,6}))?$')
        .firstMatch(limpio);
    if (partes == null) throw FormatException('No entiendo «$limpio»');
    final desde = int.parse(partes.group(1)!);
    final hasta = int.parse(partes.group(2) ?? partes.group(1)!);
    if (hasta > maximoTomo) {
      throw const FormatException('El máximo es $maximoTomo');
    }
    if (hasta < desde) {
      throw FormatException('«$limpio» no es un rango válido');
    }
    for (var n = desde; n <= hasta; n++) {
      resultado.add(n);
    }
  }
  return resultado;
}

/// Lo contrario de [leerTomos]: {1, 2, 3, 5} pasa a «1-3, 5».
String escribirTomos(Iterable<int> tomos) {
  final orden = tomos.toSet().toList()..sort();
  final trozos = <String>[];
  var i = 0;
  while (i < orden.length) {
    var j = i;
    while (j + 1 < orden.length && orden[j + 1] == orden[j] + 1) {
      j++;
    }
    trozos.add(i == j ? '${orden[i]}' : '${orden[i]}-${orden[j]}');
    i = j + 1;
  }
  return trozos.join(', ');
}

/// Para leer en voz alta: «1 al 3, 5» en vez de «1 guion 3, 5».
String tomosHablados(Iterable<int> tomos) =>
    escribirTomos(tomos).replaceAll('-', ' al ');

/// «el 7», «el 7 y el 9»... y si son muchos, por rangos.
String enumerarTomos(List<int> tomos) {
  if (tomos.length > 3) return 'los tomos ${escribirTomos(tomos)}';
  final partes = [for (final n in tomos) 'el $n'];
  if (partes.length == 1) return partes.single;
  return '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
}
