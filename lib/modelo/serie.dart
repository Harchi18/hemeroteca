import 'fechas.dart';
import 'ficha_tomo.dart';
import 'tomos.dart';

/// Los datos pueden venir de una copia pegada a mano: se comprueban al leer.
int _tomo(Object? n) {
  if (n is int && n >= 0 && n <= maximoTomo) return n;
  throw FormatException('«$n» no es un número de tomo');
}

int? _tomoONada(Object? n) => n == null ? null : _tomo(n);

class Lanzamiento {
  const Lanzamiento({
    required this.tomo,
    required this.fecha,
    this.isbn,
    this.precio,
    this.manual = false,
  });

  final int tomo;
  final DateTime fecha;
  final String? isbn;
  final double? precio;

  /// Apuntado por el usuario: el catálogo nunca lo pisa.
  final bool manual;

  bool haSalido(DateTime hoy) => diasHasta(fecha, hoy) <= 0;

  factory Lanzamiento.desdeJson(Map<String, dynamic> j) => Lanzamiento(
    tomo: _tomo(j['tomo']),
    fecha: soloDia(DateTime.parse(j['fecha'] as String)),
    isbn: j['isbn'] as String?,
    precio: (j['precio'] as num?)?.toDouble(),
    manual: j['manual'] as bool? ?? false,
  );

  Map<String, dynamic> aJson() => {
    'tomo': tomo,
    'fecha': fechaIso(fecha),
    if (isbn != null) 'isbn': isbn,
    if (precio != null) 'precio': precio,
    if (manual) 'manual': true,
  };
}

/// Qué comprar de una serie, ya decidido.
class Compra {
  const Compra({required this.huecos, this.siguiente, this.enEspera});

  /// Tomos que faltan por debajo del último que tienes.
  final List<int> huecos;

  /// El tomo que toca ahora, si ya se puede comprar (que sepamos).
  final int? siguiente;

  /// El tomo que toca, pero que aún no ha salido.
  final Lanzamiento? enEspera;

  bool get hayAlgo => huecos.isNotEmpty || siguiente != null;
}

class Serie {
  const Serie({
    required this.id,
    required this.titulo,
    this.editorial = '',
    this.total,
    this.publicados,
    this.tengo = const {},
    this.leidos = const {},
    this.isbns = const {},
    this.lanzamientos = const [],
    this.cartel,
    this.mangaUpdatesId,
    this.quiero = const {},
    this.fichas = const {},
    this.precio,
    this.sitio = '',
  });

  final String id;
  final String titulo;
  final String editorial;

  /// Número de tomos de la serie completa, si se sabe.
  final int? total;

  /// Último tomo publicado en España, si se sabe.
  final int? publicados;

  final Set<int> tengo;
  final Set<int> leidos;

  /// ISBN -> número de tomo. Se va llenando al escanear.
  final Map<String, int> isbns;
  final List<Lanzamiento> lanzamientos;

  /// Dirección de la carátula y ficha de donde sale.
  final String? cartel;
  final int? mangaUpdatesId;

  /// Tomos que se buscan aunque no toquen todavía.
  final Set<int> quiero;
  final Map<int, FichaTomo> fichas;

  /// Lo que suele costar un tomo, para los que no tengan el suyo.
  final double? precio;

  /// Dónde está guardada: «Balda de arriba».
  final String sitio;

  /// De los que tienes, los que te faltan por leer, en orden.
  List<int> get porLeer => tengo.difference(leidos).toList()..sort();

  /// Solo está apuntada para comprarla.
  bool get soloBuscada => tengo.isEmpty && quiero.isNotEmpty;

  double? precioDe(int tomo) =>
      fichas[tomo]?.precio ?? lanzamientoDe(tomo)?.precio ?? precio;

  int get ultimoMio => tengo.fold(0, (a, b) => a > b ? a : b);

  bool get completa =>
      total != null &&
      List.generate(total!, (i) => i + 1).every(tengo.contains);

  Lanzamiento? lanzamientoDe(int tomo) {
    for (final l in lanzamientos) {
      if (l.tomo == tomo) return l;
    }
    return null;
  }

  Compra compra(DateTime hoy) {
    final huecos = [
      for (var n = 1; n < ultimoMio; n++)
        if (!tengo.contains(n)) n,
    ];
    final toca = ultimoMio + 1;
    if (total != null && toca > total!) return Compra(huecos: huecos);

    final salida = lanzamientoDe(toca);
    if (salida != null) {
      return salida.haSalido(hoy)
          ? Compra(huecos: huecos, siguiente: toca)
          : Compra(huecos: huecos, enEspera: salida);
    }
    if (publicados != null && toca > publicados!) return Compra(huecos: huecos);
    return Compra(huecos: huecos, siguiente: toca);
  }

  /// Con las prisas de la tienda se marca lo que no es: esto quita un código
  /// mal asociado.
  Serie sinIsbn(String isbn) => copia(isbns: {...isbns}..remove(isbn));

  /// Hasta qué tomo pintar la cuadrícula: siempre uno más de los que tienes.
  int get tomosVisibles {
    if (total != null) return total! > ultimoMio ? total! : ultimoMio;
    var maximo = ultimoMio + 1;
    if ((publicados ?? 0) > maximo) maximo = publicados!;
    for (final l in lanzamientos) {
      if (l.tomo > maximo) maximo = l.tomo;
    }
    return maximo;
  }

  int? tomoConIsbn(String isbn) {
    final guardado = isbns[isbn];
    if (guardado != null) return guardado;
    for (final l in lanzamientos) {
      if (l.isbn == isbn) return l.tomo;
    }
    return null;
  }

  Serie copia({
    String? titulo,
    String? editorial,
    int? Function()? total,
    int? Function()? publicados,
    Set<int>? tengo,
    Set<int>? leidos,
    Map<String, int>? isbns,
    List<Lanzamiento>? lanzamientos,
    String? Function()? cartel,
    int? Function()? mangaUpdatesId,
    Set<int>? quiero,
    Map<int, FichaTomo>? fichas,
    double? Function()? precio,
    String? sitio,
  }) => Serie(
    id: id,
    titulo: titulo ?? this.titulo,
    editorial: editorial ?? this.editorial,
    total: total != null ? total() : this.total,
    publicados: publicados != null ? publicados() : this.publicados,
    tengo: tengo ?? this.tengo,
    leidos: leidos ?? this.leidos,
    isbns: isbns ?? this.isbns,
    lanzamientos: lanzamientos ?? this.lanzamientos,
    cartel: cartel != null ? cartel() : this.cartel,
    mangaUpdatesId: mangaUpdatesId != null
        ? mangaUpdatesId()
        : this.mangaUpdatesId,
    quiero: quiero ?? this.quiero,
    fichas: fichas ?? this.fichas,
    precio: precio != null ? precio() : this.precio,
    sitio: sitio ?? this.sitio,
  );

  factory Serie.desdeJson(Map<String, dynamic> j) => Serie(
    id: j['id'] as String,
    titulo: j['titulo'] as String,
    editorial: j['editorial'] as String? ?? '',
    total: _tomoONada(j['total']),
    publicados: _tomoONada(j['publicados']),
    tengo: {for (final n in j['tengo'] as List? ?? []) _tomo(n)},
    leidos: {for (final n in j['leidos'] as List? ?? []) _tomo(n)},
    isbns: {
      for (final e in (j['isbns'] as Map<String, dynamic>? ?? {}).entries)
        e.key: _tomo(e.value),
    },
    lanzamientos: [
      for (final l in j['lanzamientos'] as List? ?? [])
        Lanzamiento.desdeJson(l as Map<String, dynamic>),
    ],
    cartel: j['cartel'] as String?,
    mangaUpdatesId: j['mangaUpdatesId'] as int?,
    quiero: {for (final n in j['quiero'] as List? ?? []) _tomo(n)},
    fichas: {
      for (final e in (j['fichas'] as Map<String, dynamic>? ?? {}).entries)
        _tomo(int.tryParse(e.key)): FichaTomo.desdeJson(
          e.value as Map<String, dynamic>,
        ),
    },
    precio: (j['precio'] as num?)?.toDouble(),
    sitio: j['sitio'] as String? ?? '',
  );

  Map<String, dynamic> aJson() => {
    'id': id,
    'titulo': titulo,
    'editorial': editorial,
    'total': total,
    'publicados': publicados,
    'tengo': tengo.toList()..sort(),
    'leidos': leidos.toList()..sort(),
    // En orden, para que dos series iguales den siempre el mismo texto.
    'isbns': {for (final c in isbns.keys.toList()..sort()) c: isbns[c]},
    'lanzamientos': [for (final l in lanzamientos) l.aJson()],
    if (cartel != null) 'cartel': cartel,
    if (mangaUpdatesId != null) 'mangaUpdatesId': mangaUpdatesId,
    if (quiero.isNotEmpty) 'quiero': quiero.toList()..sort(),
    if (_fichasUtiles.isNotEmpty) 'fichas': _fichasUtiles,
    if (precio != null) 'precio': precio,
    if (sitio.isNotEmpty) 'sitio': sitio,
  };

  Map<String, dynamic> get _fichasUtiles => {
    for (final n in fichas.keys.toList()..sort())
      if (fichas[n]!.aJson() case final j when j.isNotEmpty) '$n': j,
  };
}
