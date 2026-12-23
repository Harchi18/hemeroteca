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
