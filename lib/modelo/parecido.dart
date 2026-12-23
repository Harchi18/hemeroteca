import 'fusion.dart' show normalizar;

/// Cuánto se parece un título a lo buscado: 0 es igual, 3 es nada.
int parecido(String buscado, String titulo) {
  final b = normalizar(buscado);
  final t = normalizar(titulo);
  if (b.isEmpty || t.isEmpty) return 3;
  if (t == b) return 0;
  if (t.startsWith(b)) return 1;
  if (t.contains(b)) return 2;
  // Sin una palabra de enmedio también vale: «shingeki kyojin».
  final palabras = buscado.split(RegExp(r'\s+')).map(normalizar);
  return palabras.every(t.contains) ? 2 : 3;
}

/// Si es [titulo] con alguna errata: «alchemist broderhood» es «Alchemist:
/// Brotherhood». Las palabras cortas tienen que estar bien.
bool casi(String buscado, String titulo) {
  final junto = normalizar(titulo);
  final suyas = [
    for (final p in titulo.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
      if (p.isNotEmpty) normalizar(p),
  ];
  final palabras = [
    for (final p in buscado.split(RegExp(r'\s+')))
      if (normalizar(p).isNotEmpty) normalizar(p),
  ];
  return palabras.isNotEmpty &&
      palabras.every((p) {
        if (junto.contains(p)) return true;
        final margen = p.length >= 8 ? 2 : (p.length >= 5 ? 1 : 0);
        return margen > 0 && suyas.any((s) => _erratas(p, s) <= margen);
      });
}

/// Cuántas letras hay que cambiar, poner o quitar para ir de [a] a [b].
int _erratas(String a, String b) {
  var fila = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final otra = [i];
    for (var j = 1; j <= b.length; j++) {
      final cambio = fila[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      final falta = (fila[j] < otra[j - 1] ? fila[j] : otra[j - 1]) + 1;
      otra.add(cambio < falta ? cambio : falta);
    }
    fila = otra;
  }
  return fila.last;
}

/// De todos los nombres de una obra, el que ha escrito el usuario. Si no es
/// ninguno, el [principal].
String mejorTitulo(String buscado, String principal, Iterable<String> otros) {
  var mejor = principal;
  for (final t in otros) {
    if (parecido(buscado, t) < parecido(buscado, mejor)) mejor = t;
  }
  return mejor;
}

/// Primero lo que más se parece y, a igualdad, lo más conocido. Con
/// [famaManda], uno que se llama justo así pero no conoce nadie no se pone
/// delante de otro famoso que empieza igual.
List<T> ordenar<T>(
  String buscado,
  List<T> lista, {
  required String Function(T) titulo,
  required int Function(T) fama,
  bool famaManda = false,
}) {
  final tope = lista.fold(0, (n, x) => fama(x) > n ? fama(x) : n);
  int puesto(T x) {
    final p = parecido(buscado, titulo(x));
    return famaManda && p == 0 && fama(x) * 20 < tope ? 1 : p;
  }

  return [...lista]..sort((a, b) {
    final p = puesto(a) - puesto(b);
    return p != 0 ? p : fama(b).compareTo(fama(a));
  });
}
