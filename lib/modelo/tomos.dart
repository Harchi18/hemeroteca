/// Convierte «1-14, 16» en {1, ..., 14, 16}. Lanza [FormatException] si no se
/// entiende, para que la pantalla pueda avisar en vez de guardar algo raro.
Set<int> leerTomos(String texto) {
  final resultado = <int>{};
  for (final trozo in texto.split(',')) {
    final limpio = trozo.trim();
    if (limpio.isEmpty) continue;
    final partes = RegExp(r'^(\d{1,3})(?:\s*-\s*(\d{1,3}))?$').firstMatch(limpio);
    if (partes == null) throw FormatException('No entiendo «$limpio»');
    final desde = int.parse(partes.group(1)!);
    final hasta = int.parse(partes.group(2) ?? partes.group(1)!);
    if (desde < 1 || hasta < desde) {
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
