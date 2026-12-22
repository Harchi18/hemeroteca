import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'catalogo.dart' show normalizar;
import 'coleccion.dart';
import 'manga_updates.dart';
import 'red.dart';

/// Pone carátula sola a las series que no la tienen: las añadidas a mano, las
/// de una copia o las de antes de que hubiera carátulas.
class Caratulas {
  Caratulas(this._coleccion, this._prefs, {MangaUpdates? fuente})
    : _fuente = fuente ?? MangaUpdates() {
    _coleccion.addListener(_programar);
  }

  static const _clave = 'sinCaratula';

  final Coleccion _coleccion;
  final SharedPreferences _prefs;
  final MangaUpdates _fuente;
  Timer? _espera;
  bool _ocupado = false;

  void dispose() {
    _espera?.cancel();
    _coleccion.removeListener(_programar);
    _fuente.cerrar();
  }

  /// Un momento después del último cambio, para no buscar a medio escribir.
  void _programar() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 2), revisar);
  }

  Future<void> revisar() async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      // Las que no se encuentran no se vuelven a buscar: se eligen a mano.
      final perdidas = {...?_prefs.getStringList(_clave)};
      for (final s in _coleccion.series) {
        if (s.cartel != null || perdidas.contains(normalizar(s.titulo))) {
          continue;
        }
        final MangaEncontrado? m;
        try {
          m = await _fuente.exacto(s.titulo);
        } catch (e) {
          if (e is ErrorBusqueda && e.pasajero) return;
          continue; // Una que falla no deja sin carátula a las demás.
        }
        final ahora = _coleccion.porId(s.id);
        // Puede haberla borrado, renombrado o elegido otra mientras tanto.
        if (ahora == null || ahora.cartel != null || ahora.titulo != s.titulo) {
          continue;
        }
        if (m?.cartel == null) {
          perdidas.add(normalizar(s.titulo));
          await _prefs.setStringList(_clave, [...perdidas]);
        } else {
          await _coleccion.ponerCaratula(s.id, m!.cartel, m.id);
        }
      }
    } finally {
      _ocupado = false;
    }
  }
}
