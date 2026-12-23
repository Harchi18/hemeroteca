import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/anime.dart';
import '../modelo/fechas.dart';
import '../modelo/ficha_tomo.dart';
import '../modelo/fusion.dart';
import '../modelo/lista.dart';
import '../modelo/serie.dart';
import 'catalogo.dart';
import 'kitsu.dart' show FuenteAnime;
import 'red.dart';

class TomoEscaneado {
  const TomoEscaneado(this.serie, this.tomo);
  final Serie serie;
  final int tomo;
  bool get loTengo => serie.tengo.contains(tomo);
}

/// Algo que está por salir: un tomo, un episodio o una peli.
class Salida {
  const Salida({
    required this.fecha,
    required this.titulo,
    required this.detalle,
    this.serie,
    this.anime,
  });

  final DateTime fecha;
  final String titulo;

  /// «Tomo 5», «T2 E3», «Estreno».
  final String detalle;
  final Serie? serie;
  final Anime? anime;
}

/// Una serie o un anime dentro de una lista: solo uno de los dos.
typedef EnLista = ({String titulo, String? cartel, Serie? serie, Anime? anime});

/// Todo lo del usuario: vive en memoria y se guarda en el móvil en cada cambio.
class Coleccion extends ChangeNotifier {
  Coleccion(this._prefs, {DateTime Function()? ahora})
    : _ahora = ahora ?? DateTime.now {
    _ilegibles = _prefs.getString(_claveIlegible);
    _leerAprendidos();
    final guardado = _prefs.getString(_clave);
    if (guardado == null) return;
    try {
      _poner(leer(guardado));
    } on FormatException {
      // Se aparta antes de que el siguiente guardado lo pise.
      _ilegibles = guardado;
      lecturaFallida = true;
      _prefs.setString(_claveIlegible, guardado);
    }
  }

  static const _clave = 'coleccion';
  static const _claveIlegible = 'coleccion_ilegible';
  static const _claveAnimes = 'animesAlDia4';
  static const _claveAprendidos = 'codigosAprendidos';

  /// Sube cuando hay datos nuevos (la 2, carátulas; la 3, fichas de tomo,
  /// buscados y listas). Una app vieja los perdería al guardar: con el número
  /// más alto, no la toca.
  static const _version = 3;

  final SharedPreferences _prefs;
  final DateTime Function() _ahora;
  List<Serie> _series = [];
  List<Anime> _animes = [];
  List<Lista> _listas = [];
  Catalogo catalogo = const Catalogo([]);

  /// Una colección que no se pudo leer al arrancar, guardada aparte.
  String? get datosIlegibles => _ilegibles;
  String? _ilegibles;

  /// Ha fallado justo en este arranque: estar vacía no significa haber borrado.
  bool lecturaFallida = false;

  Future<void> descartarIlegibles() async {
    _ilegibles = null;
    notifyListeners();
    await _prefs.remove(_claveIlegible);
  }

  DateTime get hoy => _ahora();

  // Series

  List<Serie> get series =>
      [..._series]
        ..sort((a, b) => normalizar(a.titulo).compareTo(normalizar(b.titulo)));

  /// Las que se tienen o se siguen, sin las que solo están apuntadas para
  /// comprar algún tomo.
  List<Serie> get estanteria => [
    for (final s in series)
      if (!s.soloBuscada) s,
  ];

  /// Series con tomos sin leer. Primero las que ya has empezado.
  List<Serie> get pila {
    bool empezada(Serie s) => s.tengo.any(s.leidos.contains);
    final pendientes = [
      for (final s in series)
        if (s.porLeer.isNotEmpty) s,
    ];
    return [
      ...pendientes.where(empezada),
      ...pendientes.where((s) => !empezada(s)),
    ];
  }

  /// Los tomos apuntados para comprar, por título.
  List<(Serie, int)> get buscados => [
    for (final s in series)
      for (final n in s.quiero.toList()..sort()) (s, n),
  ];

  int get totalTomos => _series.fold(0, (n, s) => n + s.tengo.length);

  Serie? porId(String id) => _series.where((s) => s.id == id).firstOrNull;

  Future<void> poner(Serie serie) {
    final completa = _completar(serie);
    final i = _series.indexWhere((s) => s.id == serie.id);
    if (i < 0) {
      _series.add(completa);
    } else {
      _series[i] = completa;
    }
    return _guardar();
  }

  /// La serie con lo que saben de ella el catálogo y la Biblioteca Nacional.
  Serie _completar(Serie s) {
    final aprendidos = _aprendidos[s.id];
    final suyos =
        aprendidos != null && aprendidos.$1 == '${s.titulo} ${s.editorial}'
        ? {
            for (final MapEntry(key: isbn, value: tomo)
                in aprendidos.$2.entries)
              // Lo que diga el catálogo va por delante.
              if (catalogo.conIsbn(isbn) == null) isbn: tomo,
          }
        : const <String, int>{};
    return catalogo.aplicar(
      s.copia(
        isbnsCatalogo: suyos,
        quiero: s.quiero.difference(s.tengo),
        soloBuscada: s.soloBuscada && s.tengo.isEmpty,
      ),
    );
  }

  /// Cambia una serie partiendo siempre de como está ahora mismo, no de la
  /// copia que tuviera la pantalla. Si ya no existe, no hace nada.
  Future<void> _cambiar(String id, Serie Function(Serie) cambio) async {
    final s = porId(id);
    if (s != null) await poner(cambio(s));
  }

  Future<void> quitar(String id) {
    _series.removeWhere((s) => s.id == id);
    return _guardar();
  }

  /// Con [comprado], apunta que se compró hoy. Al marcar los que ya tenías en
  /// casa no se sabe cuándo fue.
  Future<void> marcar(
    String id,
    int tomo, {
    required bool tengo,
    bool comprado = false,
  }) => _cambiar(id, (s) {
    final ficha = s.fichas[tomo] ?? const FichaTomo();
    return s.copia(
      tengo: tengo ? {...s.tengo, tomo} : ({...s.tengo}..remove(tomo)),
      quiero: tengo ? ({...s.quiero}..remove(tomo)) : null,
      fichas: tengo && !comprado
          ? null
          : {
              ...s.fichas,
              tomo: ficha.copia(comprado: () => tengo ? soloDia(hoy) : null),
            },
    );
  });

  /// Deja un tomo como estaba en [antes]: el botón «Deshacer».
  Future<void> restaurarTomo(Serie antes, int tomo) => _cambiar(antes.id, (s) {
    Set<int> como(Set<int> era, Set<int> es) =>
        era.contains(tomo) ? {...es, tomo} : ({...es}..remove(tomo));
    final ficha = antes.fichas[tomo];
    return s.copia(
      tengo: como(antes.tengo, s.tengo),
      leidos: como(antes.leidos, s.leidos),
      quiero: como(antes.quiero, s.quiero),
      fichas: {
        for (final e in s.fichas.entries)
          if (e.key != tomo) e.key: e.value,
        tomo: ?ficha,
      },
    );
  });

  Future<void> querer(String id, int tomo, {required bool quiero}) => _cambiar(
    id,
    (s) => s.copia(
      quiero: quiero ? {...s.quiero, tomo} : ({...s.quiero}..remove(tomo)),
    ),
  );

  /// Si solo estaba en la colección por ese tomo, se va entera.
  Future<void> dejarDeBuscar(String id, int tomo) async {
    final s = porId(id);
    if (s == null) return;
    final suelta =
        s.soloBuscada &&
        s.quiero.difference({tomo}).isEmpty &&
        s.fichas.isEmpty &&
        !_listas.any((l) => l.series.contains(id));
    await (suelta ? quitar(id) : querer(id, tomo, quiero: false));
  }

  /// Lo contrario, con la serie como estaba [antes].
  Future<void> reponer(Serie antes, int tomo) =>
      porId(antes.id) == null ? poner(antes) : restaurarTomo(antes, tomo);

  Future<void> cambiarFicha(
    String id,
    int tomo,
    FichaTomo Function(FichaTomo) cambio,
  ) => _cambiar(
    id,
    (s) => s.copia(
      fichas: {...s.fichas, tomo: cambio(s.fichas[tomo] ?? const FichaTomo())},
    ),
  );

  Future<void> cambiarPrecio(String id, double? precio) =>
      _cambiar(id, (s) => s.copia(precio: () => precio));

  Future<void> cambiarSitio(String id, String sitio) =>
      _cambiar(id, (s) => s.copia(sitio: sitio));

  /// Todos los que tienes de una serie, sin fecha: no se sabe cuándo fue.
  Future<void> todoLeido(String id) =>
      _cambiar(id, (s) => s.copia(leidos: {...s.leidos, ...s.tengo}));

  Future<void> todaLaPilaLeida() {
    _series = [
      for (final s in _series) s.copia(leidos: {...s.leidos, ...s.tengo}),
    ];
    return _guardar();
  }

  /// Con [hoyMismo], apunta también el día.
  Future<void> marcarLeido(
    String id,
    int tomo, {
    required bool leido,
    bool hoyMismo = false,
  }) => _cambiar(id, (s) {
    final ficha = s.fichas[tomo] ?? const FichaTomo();
    return s.copia(
      leidos: leido ? {...s.leidos, tomo} : ({...s.leidos}..remove(tomo)),
      fichas: leido && !hoyMismo
          ? null
          : {
              ...s.fichas,
              tomo: ficha.copia(leido: () => leido ? soloDia(hoy) : null),
            },
    );
  });

  /// Apunta a mano cuándo sale un tomo o, con [fecha] a null, lo quita y deja
  /// que mande el catálogo.
  Future<void> apuntarFecha(String id, int tomo, DateTime? fecha) => _cambiar(
    id,
    (s) => s.copia(
      lanzamientos: [
        for (final l in s.lanzamientos)
          if (l.tomo != tomo) l,
        if (fecha != null) Lanzamiento(tomo: tomo, fecha: fecha, manual: true),
      ],
    ),
  );

  /// Si ya la tiene, la del catálogo o la de otra edición con el mismo nombre.
  Serie? serieComo(String titulo, String editorial) {
    final buscada = Serie(id: '', titulo: titulo, editorial: editorial);
    // «Ajin» y «Ajin: Semihumano» son la misma ficha del catálogo.
    final ficha = catalogo.fichaDe(buscada);
    return _series
        .where(
          (s) =>
              (normalizar(s.titulo) == normalizar(titulo) &&
                  mismaEditorial(s.editorial, editorial)) ||
              (ficha?.es(s) ?? false),
        )
        .firstOrNull;
  }

  /// [mia] si la ha elegido el usuario y no la app.
  Future<void> ponerCaratula(
    String id,
    String? cartel,
    int? mangaUpdatesId, {
    bool mia = false,
  }) => _cambiar(
    id,
    (s) => s.copia(
      cartel: () => cartel,
      mangaUpdatesId: () => mangaUpdatesId,
      cartelMio: mia,
    ),
  );

  Future<void> recordarIsbn(String id, int tomo, String isbn) => _cambiar(
    id,
    (s) => s.copia(
      isbns: {...s.isbns, isbn: tomo},
      ajenos: {...s.ajenos}..remove(isbn),
    ),
  );

  /// `id` -> con qué título y editorial se buscaron, y sus códigos. Se guardan
  /// aparte: no son del usuario, y si corrige la serie dejan de valer.
  final _aprendidos = <String, (String, Map<String, int>)>{};

  void _leerAprendidos() {
    try {
      final json = jsonDecode(_prefs.getString(_claveAprendidos) ?? '{}');
      for (final MapEntry(key: id, value: v) in (json as Map).entries) {
        _aprendidos[id as String] = (
          v['de'] as String,
          (v['codigos'] as Map).cast<String, int>(),
        );
      }
    } catch (_) {
      _aprendidos.clear(); // Ya se volverán a buscar.
    }
  }

  Future<void> aprenderIsbns(String id, Map<String, int> nuevos) async {
    final s = porId(id);
    if (s == null || nuevos.isEmpty) return;
    final de = '${s.titulo} ${s.editorial}';
    final antes = _aprendidos[id];
    _aprendidos[id] = (de, {if (antes?.$1 == de) ...antes!.$2, ...nuevos});
    _aprendidos.removeWhere((id, _) => porId(id) == null);
    _series = [for (final x in _series) x.id == id ? _completar(x) : x];
    notifyListeners();
    await _prefs.setString(
      _claveAprendidos,
      jsonEncode({
        for (final MapEntry(key: id, value: (de, codigos))
            in _aprendidos.entries)
          id: {'de': de, 'codigos': codigos},
      }),
    );
  }

  Future<void> olvidarIsbn(String id, String isbn) =>
      _cambiar(id, (s) => s.sinIsbn(isbn));

  TomoEscaneado? buscarIsbn(String isbn) {
    for (final s in _series) {
      final tomo = s.tomoConIsbn(isbn);
      if (tomo != null) return TomoEscaneado(s, tomo);
    }
    return null;
  }

  Future<void> usarCatalogo(Catalogo nuevo) {
    catalogo = nuevo;
    _series = _series.map(_completar).toList();
    return _guardar();
  }

  // Anime

  /// Lo que estás viendo primero, luego por título.
  List<Anime> get animes => [..._animes]
    ..sort((a, b) {
      final porEstado = a.estado.index.compareTo(b.estado.index);
      return porEstado != 0
          ? porEstado
          : normalizar(a.titulo).compareTo(normalizar(b.titulo));
    });

  Anime? animePorId(String id) => _animes.where((a) => a.id == id).firstOrNull;

  /// El que ya está guardado y es el mismo que [buscado].
  Anime? animeComo(Anime buscado) => _animes
      .where(
        (a) =>
            a.mismaFicha(buscado) ??
            (a.tipo == buscado.tipo &&
                normalizar(a.titulo) == normalizar(buscado.titulo)),
      )
      .firstOrNull;

  Future<void> ponerAnime(Anime anime) {
    final i = _animes.indexWhere((a) => a.id == anime.id);
    if (i < 0) {
      _animes.add(anime);
    } else {
      _animes[i] = anime;
    }
    return _guardar();
  }

  /// Vuelve a como estaba [antes] solo lo que se marcó; lo demás puede haber
  /// cambiado mientras.
  Future<void> desmarcarAnime(Anime antes) async {
    final ahora = animePorId(antes.id);
    if (ahora == null) return;
    await ponerAnime(ahora.copia(estado: antes.estado, vistos: antes.vistos));
  }

  Future<void> quitarAnime(String id) {
    _animes.removeWhere((a) => a.id == id);
    return _guardar();
  }

  /// Como las series: siempre desde como está ahora mismo.
  Future<void> cambiarAnime(String id, Anime Function(Anime) cambio) async {
    final a = animePorId(id);
    if (a != null) await ponerAnime(cambio(a));
  }

  /// Pone al día un anime con lo que ha dicho internet, partiendo de [antes].
  /// Si alguna de sus temporadas estaba apuntada aparte, la recoge: devuelve
  /// las que ha recogido.
  ///
  /// Si se da la [fuente], las temporadas que ya no son suyas pasan a ser otro
  /// anime con lo que llevabas visto: «Baki Hanma» no es la tercera de «Baki».
  Future<List<Anime>> completarAnime(
    Anime antes,
    Anime nuevo, {
    FuenteAnime? fuente,
  }) async {
    if (fuente != null) {
      final aparte = await _desgajados(antes, nuevo, fuente);
      if (aparte.isNotEmpty) {
        nuevo = nuevo.copia(
          vistos: antes.vistos - aparte.fold<int>(0, (n, x) => n + x.vistos),
        );
        for (final x in aparte) {
          final mio = _animes.where((y) => y.mismaFicha(x) ?? false);
          if (x.vistos == 0 || mio.any((y) => y.id != antes.id)) continue;
          _animes.add(x);
        }
      }
    }
    final i = _animes.indexWhere((x) => x.id == antes.id);
    if (i < 0) return const [];
    final actual = _animes[i];
    // Solo lo de fuera: el usuario puede haber tocado el resto mientras.
    var a = actual.copia(
      episodios: () => nuevo.episodios,
      cartel: () => nuevo.cartel,
      estreno: () => nuevo.estreno,
      anio: () => nuevo.anio,
      temporadas: nuevo.temporadas,
      kitsuId: nuevo.kitsuId,
      titulo: nuevo.titulo == antes.titulo ? null : nuevo.titulo,
      vistos: actual.vistos + nuevo.vistos - antes.vistos,
    );
    final sueltas = [
      for (final x in _animes)
        if (x.id != a.id && (a.mismaFicha(x) ?? false)) x,
    ];
    for (final x in sueltas) {
      a = a.recogiendo(x);
      _animes.removeWhere((y) => y.id == x.id);
      _listas = [
        for (final l in _listas)
          l.animes.contains(x.id)
              ? l.copia(animes: {...l.animes, a.id}..remove(x.id))
              : l,
      ];
    }
    // Se avisa cada vez, y no al final: una pantalla abierta no puede seguir
    // enseñando un anime que ya no está.
    await ponerAnime(a.repasada);
    return sueltas;
  }

  Future<List<Anime>> _desgajados(
    Anime antes,
    Anime nuevo,
    FuenteAnime fuente,
  ) async {
    if (nuevo.temporadas.isEmpty) return const [];
    final suyas = {for (final t in nuevo.temporadas) ...t.ids};
    final lista = <Anime>[];
    for (final (i, t) in antes.temporadas.indexed) {
      if (t.ids.isEmpty || t.ids.any(suyas.contains)) continue;
      final a = await fuente.completar(
        Anime(
          id: '${antes.id}-${t.ids.first}',
          titulo: '',
          kitsuId: t.ids.first,
        ),
      );
      if (a.titulo.isEmpty) continue;
      suyas.addAll([for (final x in a.temporadas) ...x.ids, ...t.ids]);
      var vistos = 0;
      for (final (j, otra) in antes.temporadas.indexed) {
        if (j >= i && a.temporadas.any((x) => x.ids.any(otra.ids.contains))) {
          vistos += antes.vistosDe(j);
        }
      }
      lista.add(a.copia(vistos: vistos, estado: antes.estado).repasada);
    }
    return lista;
  }

  /// Pregunta por episodios nuevos, como mucho una vez al día. [fuenteDe] dice
  /// a quién preguntar por cada anime, o null si no se puede. Devuelve false si
  /// se ha quedado a medias; la próxima vez sigue por donde iba.
  Future<bool> actualizarAnimes(FuenteAnime? Function(Anime) fuenteDe) async {
    final dia = fechaIso(hoy);
    final guardado = _prefs.getStringList(_claveAnimes) ?? const [];
    final hechos = {if (guardado.firstOrNull == dia) ...guardado.skip(1)};
    for (final a in [..._animes]) {
      if (hechos.contains(a.id) ||
          animePorId(a.id) == null ||
          !a.deInternet ||
          a.estado == EstadoAnime.dejada ||
          (a.tipo == TipoAnime.peli &&
              a.estado == EstadoAnime.vista &&
              // Las direcciones firmadas caducan.
              !(a.cartel?.contains('X-Amz-') ?? false))) {
        continue;
      }
      final fuente = fuenteDe(a);
      if (fuente == null) continue;
      try {
        await completarAnime(a, await fuente.completar(a), fuente: fuente);
      } on ErrorBusqueda catch (e) {
        if (e.pasajero) return false;
      } catch (_) {
        // Una ficha rota no frena a las demás.
      }
      hechos.add(a.id);
      await _prefs.setStringList(_claveAnimes, [dia, ...hechos]);
    }
    return true;
  }

  // Listas

  List<Lista> get listas =>
      [..._listas]
        ..sort((a, b) => normalizar(a.nombre).compareTo(normalizar(b.nombre)));

  Lista? listaPorId(String id) => _listas.where((l) => l.id == id).firstOrNull;

  Future<void> ponerLista(Lista lista) {
    final i = _listas.indexWhere((l) => l.id == lista.id);
    if (i < 0) {
      _listas.add(lista);
    } else {
      _listas[i] = lista;
    }
    return _guardar();
  }

  Future<void> quitarLista(String id) {
    _listas.removeWhere((l) => l.id == id);
    return _guardar();
  }

  /// Mete algo en una lista o, si ya estaba, lo saca.
  Future<void> enLista(String id, {String? serie, String? anime}) async {
    Set<String> alternar(Set<String> estaban, String? cual) => cual == null
        ? estaban
        : estaban.contains(cual)
        ? ({...estaban}..remove(cual))
        : {...estaban, cual};
    final l = listaPorId(id);
    if (l == null) return;
    await ponerLista(
      l.copia(
        series: alternar(l.series, serie),
        animes: alternar(l.animes, anime),
      ),
    );
  }

  /// Lo que hay en una lista, sin lo que ya se borró de la colección.
  List<EnLista> contenido(Lista l) => [
    for (final id in l.series)
      if (porId(id) case final s?)
        (titulo: s.titulo, cartel: s.caratula, serie: s, anime: null),
    for (final id in l.animes)
      if (animePorId(id) case final a?)
        (titulo: a.titulo, cartel: a.cartel, serie: null, anime: a),
  ];

  // Lo que viene

  List<Salida> get proximas {
    final ahora = hoy;
    return [
      for (final s in _series)
        for (final l in s.lanzamientos)
          if (!s.tengo.contains(l.tomo) && diasHasta(l.fecha, ahora) >= 0)
            Salida(
              fecha: l.fecha,
              titulo: s.titulo,
              detalle: s.total == 1 ? 'Tomo único' : 'Tomo ${l.tomo}',
              serie: s,
            ),
      for (final a in _animes)
        if (a.estreno case final e?
            when a.estado != EstadoAnime.dejada &&
                (a.tipo == TipoAnime.serie || a.estado != EstadoAnime.vista) &&
                diasHasta(e.fecha, ahora) >= 0)
          Salida(
            fecha: e.fecha,
            titulo: a.titulo,
            detalle: e.etiqueta,
            anime: a,
          ),
    ]..sort((a, b) {
      final porFecha = a.fecha.compareTo(b.fecha);
      return porFecha != 0 ? porFecha : a.titulo.compareTo(b.titulo);
    });
  }

  // Guardar, copiar y restaurar

  /// Lanza [FormatException], con un mensaje para el usuario, si no vale.
  static Datos leer(String texto) {
    final Object? json;
    try {
      json = jsonDecode(texto.trim());
    } on FormatException {
      throw const FormatException('Esto no es una copia de Hemeroteca');
    }
    if (json is! Map<String, dynamic> || json['version'] is! int) {
      throw const FormatException('Esto no es una copia de Hemeroteca');
    }
    if (json['version'] as int > _version) {
      throw const FormatException(
        'La copia es de una versión más nueva de la app',
      );
    }
    final Datos datos;
    try {
      datos = (
        [
          for (final s in json['series'] as List)
            Serie.desdeJson(s as Map<String, dynamic>),
        ],
        [
          for (final a in json['animes'] as List? ?? [])
            Anime.desdeJson(a as Map<String, dynamic>),
        ],
        [
          for (final l in json['listas'] as List? ?? [])
            Lista.desdeJson(l as Map<String, dynamic>),
        ],
      );
    } catch (_) {
      throw const FormatException('La copia está incompleta o dañada');
    }
    if (datos.$1.map((s) => s.id).toSet().length != datos.$1.length ||
        datos.$2.map((a) => a.id).toSet().length != datos.$2.length ||
        datos.$3.map((l) => l.id).toSet().length != datos.$3.length) {
      throw const FormatException('La copia tiene fichas repetidas');
    }
    return datos;
  }

  void _poner(Datos datos) {
    _series = [...datos.$1];
    _animes = [...datos.$2];
    _listas = [...datos.$3];
  }

  static Map<String, dynamic> escribir(Datos d) => {
    'version': _version,
    'series': [for (final s in d.$1) s.aJson()],
    'animes': [for (final a in d.$2) a.aJson()],
    'listas': [for (final l in d.$3) l.aJson()],
  };

  Datos get datos => ([..._series], [..._animes], [..._listas]);

  String exportar() => jsonEncode(escribir(datos));

  /// Cambia todo de una vez, con datos ya comprobados.
  Future<void> sustituir(Datos nuevos) {
    _poner(nuevos);
    return usarCatalogo(catalogo);
  }

  /// Cuántas series y animes trae una copia, sin restaurarla todavía.
  (int, int) revisarCopia(String texto) {
    final (series, animes, _) = leer(texto);
    return (series.length, animes.length);
  }

  /// Sustituye todo. Si el texto no vale, lanza [FormatException] y no toca
  /// nada.
  Future<void> importar(String texto) async => sustituir(leer(texto));

  /// Añade lo de una copia a lo que ya hay, sin borrar nada.
  Future<void> juntar(String texto) =>
      sustituir(fusionar(base: sinDatos, mia: datos, otra: leer(texto)));

  int get numeroDeSeries => _series.length;
  int get numeroDeAnimes => _animes.length;

  Future<void> _guardar() async {
    final texto = exportar();
    notifyListeners();
    await _prefs.setString(_clave, texto);
  }
}
