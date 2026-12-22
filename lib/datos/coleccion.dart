import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/serie.dart';
import 'catalogo.dart';

class TomoEscaneado {
  const TomoEscaneado(this.serie, this.tomo);
  final Serie serie;
  final int tomo;
  bool get loTengo => serie.tengo.contains(tomo);
}

/// La colección entera: vive en memoria y se guarda en el móvil en cada cambio.
class Coleccion extends ChangeNotifier {
  Coleccion(this._prefs, {DateTime Function()? ahora})
    : _ahora = ahora ?? DateTime.now {
    final guardado = _prefs.getString(_clave);
    if (guardado != null) _series = _leer(guardado);
  }

  static const _clave = 'coleccion';
  static const _version = 1;

  final SharedPreferences _prefs;
  final DateTime Function() _ahora;
  List<Serie> _series = [];

  DateTime get hoy => _ahora();

  List<Serie> get series => [..._series]
    ..sort((a, b) => normalizar(a.titulo).compareTo(normalizar(b.titulo)));

  int get totalTomos => _series.fold(0, (n, s) => n + s.tengo.length);

  Serie? porId(String id) {
    for (final s in _series) {
      if (s.id == id) return s;
    }
    return null;
  }

  static List<Serie> _leer(String texto) {
    final json = jsonDecode(texto);
    if (json is! Map<String, dynamic> || json['version'] != _version) {
      throw const FormatException('No es una copia de Hemeroteca');
    }
    return [
      for (final s in json['series'] as List)
        Serie.desdeJson(s as Map<String, dynamic>),
    ];
  }

  String exportar() => jsonEncode({
    'version': _version,
    'series': [for (final s in _series) s.aJson()],
  });

  /// Sustituye la colección. Si el texto no vale, lanza y no toca nada.
  Future<int> importar(String texto) async {
    final List<Serie> nuevas;
    try {
      nuevas = _leer(texto);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('La copia está incompleta o dañada');
    }
    _series = nuevas;
    await _guardar();
    return nuevas.length;
  }

  Future<void> _guardar() async {
    notifyListeners();
    await _prefs.setString(_clave, exportar());
  }

  Future<void> poner(Serie serie) {
    final i = _series.indexWhere((s) => s.id == serie.id);
    if (i < 0) {
      _series.add(serie);
    } else {
      _series[i] = serie;
    }
    return _guardar();
  }

  Future<void> quitar(String id) {
    _series.removeWhere((s) => s.id == id);
    return _guardar();
  }

  Future<void> cambiarTengo(String id, int tomo) {
    final s = porId(id)!;
    final tengo = {...s.tengo};
    if (!tengo.remove(tomo)) tengo.add(tomo);
    return poner(s.copia(tengo: tengo));
  }

  Future<void> cambiarLeido(String id, int tomo) {
    final s = porId(id)!;
    final leidos = {...s.leidos};
    if (!leidos.remove(tomo)) leidos.add(tomo);
    return poner(s.copia(leidos: leidos));
  }

  /// Asocia el código a un tomo para reconocerlo la próxima vez.
  Future<void> recordarIsbn(String id, int tomo, String isbn) {
    final s = porId(id)!;
    return poner(s.copia(isbns: {...s.isbns, isbn: tomo}));
  }

  TomoEscaneado? buscarIsbn(String isbn) {
    for (final s in _series) {
      final tomo = s.tomoConIsbn(isbn);
      if (tomo != null) return TomoEscaneado(s, tomo);
    }
    return null;
  }

  Future<void> aplicarCatalogo(Catalogo catalogo) {
    _series = [for (final s in _series) catalogo.aplicar(s)];
    return _guardar();
  }

  /// Lo que falta por salir de tus series, por fecha.
  List<(Serie, Lanzamiento)> get proximos => [
    for (final s in _series)
      for (final l in s.lanzamientos)
        if (!s.tengo.contains(l.tomo) && !l.haSalido(hoy)) (s, l),
  ]..sort((a, b) => a.$2.fecha.compareTo(b.$2.fecha));
}
