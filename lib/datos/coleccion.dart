import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/anime.dart';
import '../modelo/fechas.dart';
import '../modelo/fusion.dart';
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

/// Todo lo del usuario: vive en memoria y se guarda en el móvil en cada cambio.
class Coleccion extends ChangeNotifier {
  Coleccion(this._prefs, {DateTime Function()? ahora})
    : _ahora = ahora ?? DateTime.now {
    _ilegibles = _prefs.getString(_claveIlegible);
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

  /// La 2 trae carátulas. Una app vieja las perdería al guardar: con el número
  /// más alto, no la toca.
  static const _version = 2;

  final SharedPreferences _prefs;
  final DateTime Function() _ahora;
  List<Serie> _series = [];
  List<Anime> _animes = [];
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

  int get totalTomos => _series.fold(0, (n, s) => n + s.tengo.length);

  Serie? porId(String id) => _series.where((s) => s.id == id).firstOrNull;

  Future<void> poner(Serie serie) {
    final completa = catalogo.aplicar(serie);
    final i = _series.indexWhere((s) => s.id == serie.id);
    if (i < 0) {
      _series.add(completa);
    } else {
      _series[i] = completa;
    }
    return _guardar();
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

  Future<void> marcar(String id, int tomo, {required bool tengo}) => _cambiar(
    id,
    (s) => s.copia(
      tengo: tengo ? {...s.tengo, tomo} : ({...s.tengo}..remove(tomo)),
    ),
  );

  Future<void> marcarLeido(String id, int tomo, {required bool leido}) =>
      _cambiar(
        id,
        (s) => s.copia(
          leidos: leido ? {...s.leidos, tomo} : ({...s.leidos}..remove(tomo)),
        ),
      );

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
  Serie? serieComo(String titulo, String editorial) => _series
      .where(
        (s) =>
            normalizar(s.titulo) == normalizar(titulo) &&
            mismaEditorial(s.editorial, editorial),
      )
      .firstOrNull;

  Future<void> ponerCaratula(String id, String? cartel, int? mangaUpdatesId) =>
      _cambiar(
        id,
        (s) =>
            s.copia(cartel: () => cartel, mangaUpdatesId: () => mangaUpdatesId),
      );

  Future<void> recordarIsbn(String id, int tomo, String isbn) =>
      _cambiar(id, (s) => s.copia(isbns: {...s.isbns, isbn: tomo}));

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
    _series = [for (final s in _series) nuevo.aplicar(s)];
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

  /// Pregunta por episodios nuevos, como mucho una vez al día. [fuenteDe] dice
  /// a quién preguntar por cada anime, o null si no se puede.
  Future<void> actualizarAnimes(FuenteAnime? Function(Anime) fuenteDe) async {
    final dia = fechaIso(hoy);
    if (_prefs.getString('animesAlDia') == dia) return;
    final pendientes = [
      for (final a in _animes)
        if (a.deInternet &&
            a.estado != EstadoAnime.dejada &&
            (a.tipo == TipoAnime.serie || a.estado != EstadoAnime.vista))
          a,
    ];
    var cambios = false;
    var cortado = false;
    for (final a in pendientes) {
      final fuente = fuenteDe(a);
      if (fuente == null) continue;
      final Anime nuevo;
      try {
        nuevo = await fuente.completar(a);
      } catch (e) {
        cortado = e is ErrorBusqueda && e.pasajero;
        if (cortado) break;
        continue; // Una ficha rota no frena a las demás.
      }
      final i = _animes.indexWhere((x) => x.id == a.id);
      if (i < 0) continue;
      // Solo lo de fuera: el usuario puede haber tocado el resto mientras.
      _animes[i] = _animes[i].copia(
        episodios: () => nuevo.episodios,
        cartel: () => nuevo.cartel,
        estreno: () => nuevo.estreno,
      );
      cambios = true;
    }
    // Sin red se reintenta la próxima vez que se abra la app.
    if (!cortado) await _prefs.setString('animesAlDia', dia);
    if (cambios) await _guardar();
  }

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
      );
    } catch (_) {
      throw const FormatException('La copia está incompleta o dañada');
    }
    if (datos.$1.map((s) => s.id).toSet().length != datos.$1.length ||
        datos.$2.map((a) => a.id).toSet().length != datos.$2.length) {
      throw const FormatException('La copia tiene fichas repetidas');
    }
    return datos;
  }

  void _poner(Datos datos) {
    _series = [...datos.$1];
    _animes = [...datos.$2];
  }

  static Map<String, dynamic> escribir(Datos d) => {
    'version': _version,
    'series': [for (final s in d.$1) s.aJson()],
    'animes': [for (final a in d.$2) a.aJson()],
  };

  Datos get datos => ([..._series], [..._animes]);

  String exportar() => jsonEncode(escribir(datos));

  /// Cambia todo de una vez, con datos ya comprobados.
  Future<void> sustituir(Datos nuevos) {
    _poner(nuevos);
    return usarCatalogo(catalogo);
  }

  /// Cuántas series y animes trae una copia, sin restaurarla todavía.
  (int, int) revisarCopia(String texto) {
    final (series, animes) = leer(texto);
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
