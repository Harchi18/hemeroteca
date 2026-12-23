import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/serie.dart';
import 'catalogo.dart' show normalizar;
import 'coleccion.dart';
import 'kitsu.dart';
import 'manga_updates.dart';
import 'red.dart';

/// Pone carátula sola a las series que no la tienen, y las busca también para
/// las novedades, que no son del usuario.
class Caratulas extends ChangeNotifier {
  Caratulas(
    this._coleccion,
    this._prefs, {
    MangaUpdates? fuente,
    Kitsu? respaldo,
  }) : _fuente = fuente ?? MangaUpdates(),
       _respaldo = respaldo ?? Kitsu() {
    _coleccion.addListener(_programar);
    _sueltas.addAll(
      (jsonDecode(_prefs.getString(_claveSueltas) ?? '{}') as Map)
          .cast<String, String>(),
    );
  }

  /// Desde que se busca en dos sitios: las de antes merecen otro intento.
  static const _clave = 'sinCaratula3';
  static const _claveSueltas = 'caratulasSueltas';

  final Coleccion _coleccion;
  final SharedPreferences _prefs;
  final MangaUpdates _fuente;
  final Kitsu _respaldo;
  Timer? _espera;
  bool _ocupado = false;

  /// Título -> dirección, o vacío si no hay.
  final _sueltas = <String, String>{};
  final _pedidas = <String>[];
  bool _pidiendo = false;
  bool _cerrado = false;

  @override
  void dispose() {
    _cerrado = true;
    _espera?.cancel();
    _coleccion.removeListener(_programar);
    _fuente.cerrar();
    _respaldo.cerrar();
    super.dispose();
  }

  /// Un momento después del último cambio, para no buscar a medio escribir.
  void _programar() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 2), revisar);
  }

  /// La ficha de MangaUpdates con la carátula de Kitsu, que suele ser la del
  /// primer tomo y no la del último japonés.
  Future<MangaEncontrado?> _encontrar(String titulo) async {
    final m = await _fuente.exacto(titulo);
    for (final t in {
      if (m != null && m.original.isNotEmpty) m.original,
      ...variantes(titulo),
    }) {
      final cartel = (await _respaldo.carteles(t))[normalizar(t)];
      if (cartel != null) {
        return (m ?? MangaEncontrado(titulo: titulo)).con(
          titulo: titulo,
          original: '',
          cartel: cartel,
        );
      }
    }
    return m?.cartel == null ? null : m;
  }

  /// Le falta, o tiene la de un tomo que a saber si ha salido aquí.
  static bool _mejorable(Serie s) =>
      !s.cartelMio &&
      s.portadaDe(1) == null &&
      (s.cartel == null || s.cartel!.contains('mangaupdates.com'));

  Future<void> revisar() async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      // Las que no se encuentran no se vuelven a buscar: se eligen a mano.
      final perdidas = {...?_prefs.getStringList(_clave)};
      for (final s in _coleccion.series) {
        if (!_mejorable(s) || perdidas.contains(normalizar(s.titulo))) {
          continue;
        }
        final MangaEncontrado? m;
        try {
          m = await _encontrar(s.titulo);
        } catch (e) {
          if (e is ErrorBusqueda && e.pasajero) return;
          continue; // Una que falla no deja sin carátula a las demás.
        }
        final ahora = _coleccion.porId(s.id);
        // Puede haberla borrado, renombrado o elegido otra mientras tanto.
        if (ahora == null ||
            ahora.cartelMio ||
            ahora.cartel != s.cartel ||
            ahora.titulo != s.titulo) {
          continue;
        }
        if (m == null || m.cartel!.contains('mangaupdates.com')) {
          perdidas.add(normalizar(s.titulo));
          await _prefs.setStringList(_clave, [...perdidas]);
        }
        if (m != null && (s.cartel == null || m.cartel != s.cartel)) {
          await _coleccion.ponerCaratula(
            s.id,
            m.cartel,
            m.id ?? s.mangaUpdatesId,
          );
        }
      }
    } finally {
      _ocupado = false;
    }
  }

  /// La de un título cualquiera, si ya se sabe. Si no, la pide y avisa cuando
  /// llegue.
  String? de(String titulo) {
    final clave = normalizar(titulo);
    final url = _sueltas[clave];
    if (url != null) return url.isEmpty ? null : url;
    if (!_pedidas.contains(titulo)) {
      _pedidas.add(titulo);
      if (!_pidiendo) scheduleMicrotask(_pedir);
    }
    return null;
  }

  Future<void> _pedir() async {
    if (_pidiendo) return;
    _pidiendo = true;
    try {
      while (_pedidas.isNotEmpty && !_cerrado) {
        final titulo = _pedidas.first;
        String? url;
        try {
          url = (await _encontrar(titulo))?.cartel;
        } catch (e) {
          if (e is ErrorBusqueda && e.pasajero) {
            _pedidas.clear(); // Se pedirán otra vez al volver a la pantalla.
            return;
          }
        }
        if (_cerrado) return;
        _sueltas[normalizar(titulo)] = url ?? '';
        _pedidas.remove(titulo);
        // Las que no se encuentran, solo hasta cerrar la app: puede que mañana sí.
        await _prefs.setString(
          _claveSueltas,
          jsonEncode({..._sueltas}..removeWhere((_, url) => url.isEmpty)),
        );
        notifyListeners();
      }
    } finally {
      _pidiendo = false;
    }
  }
}
