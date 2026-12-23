import 'fechas.dart';
import 'ficha_tomo.dart';
import 'portada_isbn.dart';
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
  const Compra({
    required this.huecos,
    this.siguiente,
    this.enEspera,
    this.seguro = true,
  });

  /// Tomos que faltan por debajo del último que tienes.
  final List<int> huecos;

  /// El tomo que toca ahora, si ya se puede comprar (que sepamos).
  final int? siguiente;

  /// El tomo que toca, pero que aún no ha salido.
  final Lanzamiento? enEspera;

  /// Consta que [siguiente] ya ha salido. Si no, solo se supone.
  final bool seguro;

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
    this.cartelMio = false,
    this.isbnsCatalogo = const {},
    this.ajenos = const {},
    this.soloBuscada = false,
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

  /// La carátula la ha elegido el usuario: no se cambia por otra.
  final bool cartelMio;

  /// Los que trae el catálogo o se aprenden de la Biblioteca Nacional. No van
  /// en la copia: no son del usuario.
  final Map<String, int> isbnsCatalogo;

  /// Códigos que el usuario ha dicho que no son de esta serie.
  final Set<String> ajenos;

  /// Está solo porque busca algún tomo: no se cuenta como suya.
  final bool soloBuscada;

  /// Un tomo reimpreso puede tener más de uno.
  Set<String> isbnsDe(int tomo) => {
    ?lanzamientoDe(tomo)?.isbn,
    for (final e in isbnsCatalogo.entries)
      if (e.value == tomo && !ajenos.contains(e.key)) e.key,
    for (final e in isbns.entries)
      if (e.value == tomo) e.key,
  };

  /// La que ha puesto el usuario o la de la edición española.
  String? portadaDe(int tomo) =>
      fichas[tomo]?.portada ?? portadaIsbn(isbnsDe(tomo).firstOrNull);

  /// Otra, por si esa no existe: la de otra tirada o, si es una foto hecha con
  /// otro móvil, la de siempre.
  String? otraPortadaDe(int tomo) => portadaIsbn(
    isbnsDe(tomo).elementAtOrNull(fichas[tomo]?.portada == null ? 1 : 0),
  );

  /// La cara de la serie: la elegida o la de su primer tomo. [cartel] es de
  /// donde sea, y a veces de un tomo que aquí ni ha salido.
  String? get caratula => cartelMio ? cartel : portadaDe(1) ?? cartel;

  /// De los que tienes, los que te faltan por leer, en orden.
  List<int> get porLeer => tengo.difference(leidos).toList()..sort();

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
    // Si ya hay uno posterior en las tiendas, este también.
    final consta =
        (publicados ?? 0) >= toca ||
        lanzamientos.any((l) => l.tomo > toca && l.haSalido(hoy));
    if (publicados != null && !consta) return Compra(huecos: huecos);
    return Compra(huecos: huecos, siguiente: toca, seguro: consta);
  }

  /// Con las prisas de la tienda se marca lo que no es: esto quita un código
  /// mal asociado.
  Serie sinIsbn(String isbn) =>
      copia(isbns: {...isbns}..remove(isbn), ajenos: {...ajenos, isbn});

  /// Algunas empiezan en el cero.
  int get primerTomo => tengo.contains(0) || isbnsDe(0).isNotEmpty ? 0 : 1;

  /// Hasta qué tomo pintar la cuadrícula: los que hay en España. Si no se sabe
  /// cuántos son, uno más de los que tienes.
  int get tomosVisibles => [
    ultimoMio,
    ?publicados,
    if (publicados == null) ...[total ?? ultimoMio + 1, ...isbns.values],
    ...quiero,
    for (final l in lanzamientos) l.tomo,
  ].reduce((a, b) => a > b ? a : b);

  int? tomoConIsbn(String isbn) {
    final guardado = isbns[isbn];
    if (guardado != null) return guardado;
    if (ajenos.contains(isbn)) return null;
    for (final l in lanzamientos) {
      if (l.isbn == isbn) return l.tomo;
    }
    return isbnsCatalogo[isbn];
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
    bool? cartelMio,
    Map<String, int>? isbnsCatalogo,
    Set<String>? ajenos,
    bool? soloBuscada,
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
    cartelMio: cartelMio ?? this.cartelMio,
    isbnsCatalogo: isbnsCatalogo ?? this.isbnsCatalogo,
    ajenos: ajenos ?? this.ajenos,
    soloBuscada: soloBuscada ?? this.soloBuscada,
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
    cartelMio: j['cartelMio'] as bool? ?? false,
    ajenos: {...(j['ajenos'] as List? ?? const []).cast<String>()},
    soloBuscada: j['soloBuscada'] as bool? ?? false,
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
    if (cartelMio) 'cartelMio': true,
    if (ajenos.isNotEmpty) 'ajenos': ajenos.toList()..sort(),
    if (soloBuscada) 'soloBuscada': true,
  };

  Map<String, dynamic> get _fichasUtiles => {
    for (final n in fichas.keys.toList()..sort())
      if (fichas[n]!.aJson() case final j when j.isNotEmpty) '$n': j,
  };
}
