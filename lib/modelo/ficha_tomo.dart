import 'fechas.dart';

/// Lo que se apunta de un tomo concreto. Todo es opcional.
class FichaTomo {
  const FichaTomo({
    this.portada,
    this.precio,
    this.comprado,
    this.leido,
    this.nota,
    this.comentario = '',
  });

  /// Una dirección de internet o `foto:nombre.jpg`, hecha con este móvil.
  final String? portada;
  final double? precio;
  final DateTime? comprado;
  final DateTime? leido;

  /// Del 1 al 10.
  final int? nota;
  final String comentario;

  FichaTomo copia({
    String? Function()? portada,
    double? Function()? precio,
    DateTime? Function()? comprado,
    DateTime? Function()? leido,
    int? Function()? nota,
    String? comentario,
  }) => FichaTomo(
    portada: portada != null ? portada() : this.portada,
    precio: precio != null ? precio() : this.precio,
    comprado: comprado != null ? comprado() : this.comprado,
    leido: leido != null ? leido() : this.leido,
    nota: nota != null ? nota() : this.nota,
    comentario: comentario ?? this.comentario,
  );

  factory FichaTomo.desdeJson(Map<String, dynamic> j) {
    DateTime? dia(String campo) => j[campo] == null
        ? null
        : soloDia(DateTime.parse(j[campo] as String));
    return FichaTomo(
      portada: j['portada'] as String?,
      precio: (j['precio'] as num?)?.toDouble(),
      comprado: dia('comprado'),
      leido: dia('leido'),
      nota: j['nota'] as int?,
      comentario: j['comentario'] as String? ?? '',
    );
  }

  Map<String, dynamic> aJson() => {
    if (portada != null) 'portada': portada,
    if (precio != null) 'precio': precio,
    if (comprado != null) 'comprado': fechaIso(comprado!),
    if (leido != null) 'leido': fechaIso(leido!),
    if (nota != null) 'nota': nota,
    if (comentario.isNotEmpty) 'comentario': comentario,
  };
}

/// «9,95» o «9.95 €» → 9.95. Null si no es un precio.
double? leerPrecio(String texto) {
  final limpio = texto.replaceAll('€', '').replaceAll(',', '.').trim();
  final n = double.tryParse(limpio);
  return n == null || n.isNaN || n < 0 || n > 9999 ? null : n;
}

/// 9.95 → «9,95 €»; 12 → «12 €».
String escribirPrecio(double precio) {
  final texto = precio == precio.roundToDouble()
      ? '${precio.round()}'
      : precio.toStringAsFixed(2).replaceAll('.', ',');
  return '$texto €';
}
