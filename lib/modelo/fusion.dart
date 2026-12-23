import 'dart:convert';

import 'anime.dart';
import 'ficha_tomo.dart';
import 'lista.dart';
import 'serie.dart';

/// Todo lo que guarda el usuario.
typedef Datos = (List<Serie>, List<Anime>, List<Lista>);

const Datos sinDatos = ([], [], []);

/// Junta los cambios de dos móviles a partir de [base], lo último que ambos
/// tenían igual. Lo que solo ha cambiado en un lado se toma de ese lado; si ha
/// cambiado en los dos, se mezcla tomo a tomo. Ante la duda no se borra nada.
Datos fusionar({
  required Datos base,
  required Datos mia,
  required Datos otra,
}) {
  // La misma serie añadida en dos móviles se queda con un solo `id`: las listas
  // que apuntaban al otro tienen que enterarse.
  final cambios = <String, String>{};
  final series = _fusionar(
    base.$1,
    mia.$1,
    otra.$1,
    id: (s) => s.id,
    gemelas: (a, b) =>
        normalizar(a.titulo) == normalizar(b.titulo) &&
        mismaEditorial(a.editorial, b.editorial),
    json: (s) => s.aJson(),
    ajeno: const ['publicados', 'cartel', 'mangaUpdatesId', 'isbns'],
    mezclar: _mezclarSerie,
    cambios: cambios,
  );
  final animes = _fusionar(
    base.$2,
    mia.$2,
    otra.$2,
    id: (a) => a.id,
    gemelas: (a, b) =>
        a.tipo == b.tipo &&
        (a.mismaFicha(b) ?? normalizar(a.titulo) == normalizar(b.titulo)),
    json: (a) => a.aJson(),
    ajeno: const ['cartel', 'estreno', 'anio', 'episodios', 'temporadas'],
    mezclar: _mezclarAnime,
    cambios: cambios,
  );
  List<Lista> alDia(List<Lista> listas) => [
    for (final l in listas)
      l.copia(
        series: {for (final x in l.series) cambios[x] ?? x},
        animes: {for (final x in l.animes) cambios[x] ?? x},
      ),
  ];
  return (
    series,
    animes,
    _fusionar(
      base.$3,
      alDia(mia.$3),
      otra.$3,
      id: (l) => l.id,
      gemelas: (a, b) => normalizar(a.nombre) == normalizar(b.nombre),
      json: (l) => l.aJson(),
      ajeno: const [],
      mezclar: _mezclarLista,
      cambios: {},
    ),
  );
}

/// Solo lo del usuario. Las fechas del catálogo no se sincronizan: cada móvil
/// se las pone, y así no parecen cambios suyos.
Datos sinCatalogo(Datos d) => (
  [
    for (final s in d.$1)
      s.copia(lanzamientos: s.lanzamientos.where((l) => l.manual).toList()),
  ],
  d.$2,
  d.$3,
);

bool mismosDatos(Datos a, Datos b) => _huella(a) == _huella(b);

String _huella(Datos d) {
  final series = [for (final s in d.$1) s.aJson()]
    ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  final animes = [for (final a in d.$2) a.aJson()]
    ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  final listas = [for (final l in d.$3) l.aJson()]
    ..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
  return jsonEncode([series, animes, listas]);
}

List<T> _fusionar<T extends Object>(
  List<T> base,
  List<T> mia,
  List<T> otra, {
  required String Function(T) id,
  required bool Function(T, T) gemelas,
  required Map<String, dynamic> Function(T) json,

  /// Campos que cambian solos y no cuentan como que alguien la haya tocado.
  required List<String> ajeno,
  required T Function(T? base, T mia, T otra) mezclar,

  /// Aquí se apunta qué `id` mío pasa a ser cuál.
  required Map<String, String> cambios,
}) {
  bool iguales(T? a, T b) =>
      a != null && jsonEncode(json(a)) == jsonEncode(json(b));
  String propio(T x) =>
      jsonEncode(json(x)..removeWhere((campo, _) => ajeno.contains(campo)));
  bool tocada(T? antes, T ahora) =>
      antes == null || propio(antes) != propio(ahora);

  final b = {for (final x in base) id(x): x};
  final m = {for (final x in mia) id(x): x};
  final deLaOtra = {for (final x in otra) id(x)};
  final resultado = <T>[];

  for (final suya in otra) {
    final antes = b[id(suya)];
    var mio = m.remove(id(suya));
    if (mio == null && antes == null) {
      // La misma serie añadida por separado en cada móvil tiene dos ids.
      final gemela = m.values
          .where(
            (x) =>
                !b.containsKey(id(x)) &&
                !deLaOtra.contains(id(x)) &&
                gemelas(x, suya),
          )
          .firstOrNull;
      if (gemela != null) {
        mio = m.remove(id(gemela));
        cambios[id(gemela)] = id(suya);
      }
    }
    if (mio == null) {
      // La borré yo y nadie la ha tocado desde entonces: sigue borrada.
      if (tocada(antes, suya)) resultado.add(suya);
    } else if (iguales(antes, mio)) {
      resultado.add(suya);
    } else if (iguales(antes, suya)) {
      resultado.add(mio);
    } else {
      resultado.add(mezclar(antes, mio, suya));
    }
  }
  // Lo que queda solo está en este móvil: nuevo, o borrado en el otro.
  for (final mio in m.values) {
    if (tocada(b[id(mio)], mio)) resultado.add(mio);
  }
  return resultado;
}

/// Lo mío si lo he cambiado; si no, lo del otro.
T _elegir<T>(T base, T mia, T otra) => mia == base ? otra : mia;

Set<T> _conjunto<T>(Set<T> base, Set<T> mia, Set<T> otra) => {
  for (final n in {...mia, ...otra})
    if (_elegir(base.contains(n), mia.contains(n), otra.contains(n))) n,
};

/// Tomo a tomo: cada móvil puede haber apuntado la fecha de uno distinto.
List<Lanzamiento> _salidas(Serie base, Serie mia, Serie otra) {
  Lanzamiento? elegir(int tomo) {
    String? texto(Serie s) {
      final l = s.lanzamientoDe(tomo);
      return l == null ? null : jsonEncode(l.aJson());
    }

    return texto(mia) == texto(base)
        ? otra.lanzamientoDe(tomo)
        : mia.lanzamientoDe(tomo);
  }

  final tomos = {
    for (final l in [...mia.lanzamientos, ...otra.lanzamientos]) l.tomo,
  }.toList()..sort();
  return [for (final n in tomos) ?elegir(n)];
}

/// Campo a campo: en un móvil se apuntó el precio y en el otro la nota.
Map<int, FichaTomo> _fichas(Serie base, Serie mia, Serie otra) {
  FichaTomo una(int n) {
    Map<String, dynamic> json(Serie s) => s.fichas[n]?.aJson() ?? const {};
    final (b, m, o) = (json(base), json(mia), json(otra));
    return FichaTomo.desdeJson({
      for (final campo in {...m.keys, ...o.keys})
        campo: ?_elegir(b[campo], m[campo], o[campo]),
    });
  }

  return {
    for (final n in {...mia.fichas.keys, ...otra.fichas.keys}) n: una(n),
  };
}

Lista _mezclarLista(Lista? antes, Lista mia, Lista otra) {
  final base = antes ?? Lista(id: otra.id, nombre: '');
  return Lista(
    id: otra.id,
    nombre: _elegir(base.nombre, mia.nombre, otra.nombre),
    series: _conjunto(base.series, mia.series, otra.series),
    animes: _conjunto(base.animes, mia.animes, otra.animes),
  );
}

Serie _mezclarSerie(Serie? antes, Serie mia, Serie otra) {
  final base = antes ?? Serie(id: otra.id, titulo: '');
  final tengo = _conjunto(base.tengo, mia.tengo, otra.tengo);
  return Serie(
    id: otra.id,
    titulo: _elegir(base.titulo, mia.titulo, otra.titulo),
    editorial: _elegir(base.editorial, mia.editorial, otra.editorial),
    total: _elegir(base.total, mia.total, otra.total),
    publicados: _elegir(base.publicados, mia.publicados, otra.publicados),
    tengo: tengo,
    leidos: _conjunto(base.leidos, mia.leidos, otra.leidos),
    isbns: {
      for (final c in {...mia.isbns.keys, ...otra.isbns.keys})
        c: ?_elegir(base.isbns[c], mia.isbns[c], otra.isbns[c]),
    },
    lanzamientos: _salidas(base, mia, otra),
    cartel:
        _elegir(base.cartel, mia.cartel, otra.cartel) ??
        mia.cartel ??
        otra.cartel,
    mangaUpdatesId:
        _elegir(base.mangaUpdatesId, mia.mangaUpdatesId, otra.mangaUpdatesId) ??
        mia.mangaUpdatesId ??
        otra.mangaUpdatesId,
    quiero: _conjunto(
      base.quiero,
      mia.quiero,
      otra.quiero,
    ).difference(tengo),
    ajenos: _conjunto(base.ajenos, mia.ajenos, otra.ajenos),
    soloBuscada: tengo.isEmpty && mia.soloBuscada && otra.soloBuscada,
    fichas: _fichas(base, mia, otra),
    precio: _elegir(base.precio, mia.precio, otra.precio),
    sitio: _elegir(base.sitio, mia.sitio, otra.sitio),
    cartelMio: _elegir(base.cartelMio, mia.cartelMio, otra.cartelMio),
  );
}

Anime _mezclarAnime(Anime? antes, Anime mia, Anime otra) {
  final base = antes ?? Anime(id: otra.id, titulo: '');
  final cambianLosDos = mia.vistos != base.vistos && otra.vistos != base.vistos;
  return Anime(
    id: otra.id,
    tmdbId: otra.tmdbId ?? mia.tmdbId,
    kitsuId: otra.kitsuId ?? mia.kitsuId,
    titulo: _elegir(base.titulo, mia.titulo, otra.titulo),
    tipo: _elegir(base.tipo, mia.tipo, otra.tipo),
    estado: _elegir(base.estado, mia.estado, otra.estado),
    vistos: cambianLosDos
        ? (mia.vistos > otra.vistos ? mia.vistos : otra.vistos)
        : _elegir(base.vistos, mia.vistos, otra.vistos),
    episodios: _elegir(base.episodios, mia.episodios, otra.episodios),
    nota: _elegir(base.nota, mia.nota, otra.nota),
    anio: mia.anio ?? otra.anio,
    cartel: mia.cartel ?? otra.cartel,
    estreno: mia.estreno ?? otra.estreno,
    temporadas: mia.temporadas.length >= otra.temporadas.length
        ? mia.temporadas
        : otra.temporadas,
  );
}

/// «Milky Way» es la misma que «Milky Way Ediciones», y si falta no estorba.
bool mismaEditorial(String a, String b) {
  final x = normalizar(a);
  final y = normalizar(b);
  return x.startsWith(y) || y.startsWith(x);
}

String normalizar(String texto) {
  const con = 'áàäâāéèëêēíìïîīóòöôōúùüûūñç';
  const sin = 'aaaaaeeeeeiiiiiooooouuuuunc';
  final b = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    final i = con.indexOf(c);
    b.write(i < 0 ? c : sin[i]);
  }
  // Letras y números de cualquier idioma: hay títulos en japonés.
  return b.toString().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
}
