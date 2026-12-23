import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import 'bne.dart';
import 'coleccion.dart';
import 'manga_updates.dart' show variantes;
import 'mangadex.dart';
import 'red.dart';

/// Lo que la app se aprende sola de cada serie, con calma y en segundo plano:
///
/// - los códigos de barras de sus tomos, para que en la tienda el escáner
///   responda al momento y sin cobertura;
/// - la portada de cada tomo.
class Documentalista {
  Documentalista(
    this._coleccion,
    this._prefs, {
    http.Client? cliente,
    this.pausa = const Duration(seconds: 1),
  }) : _cliente = cliente ?? http.Client() {
    _coleccion.addListener(_programar);
  }

  static const _claveCodigos = 'codigosMirados';
  static const _clavePortadas = 'portadasMiradas';

  /// Salen tomos nuevos: cada tanto se vuelve a mirar.
  static const _cada = 21;

  final Coleccion _coleccion;
  final SharedPreferences _prefs;
  final http.Client _cliente;
  final Duration pausa;
  late final _bne = BibliotecaNacional(cliente: _cliente);
  late final _mangadex = MangaDex(cliente: _cliente);
  Timer? _espera;
  bool _ocupado = false;
  bool _cerrado = false;

  void dispose() {
    _cerrado = true;
    _espera?.cancel();
    _coleccion.removeListener(_programar);
    _cliente.close();
  }

  void _programar() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 4), revisar);
  }

  Future<void> revisar() async {
    if (_ocupado || _cerrado) return;
    _ocupado = true;
    try {
      // Una fuente caída no deja sin la otra.
      await _repasar(_clavePortadas, _portadasDe);
      await _repasar(_claveCodigos, _codigosDe);
    } finally {
      _ocupado = false;
    }
  }

  Future<void> _repasar(
    String clave,
    Future<void> Function(Serie) buscar,
  ) async {
    final miradas = <String, String>{};
    try {
      miradas.addAll(
        (jsonDecode(_prefs.getString(clave) ?? '{}') as Map)
            .cast<String, String>(),
      );
    } on FormatException {
      // Se empieza de cero.
    }
    for (final s in _coleccion.series) {
      if (_cerrado) return;
      // El título va en la marca: si lo cambias, se mira otra vez.
      final marca = '${s.id} ${s.titulo} ${s.mangaUpdatesId ?? ''}';
      final cuando = DateTime.tryParse(miradas[marca] ?? '');
      if (cuando != null && -diasHasta(cuando, _coleccion.hoy) < _cada) {
        continue;
      }
      try {
        await buscar(s);
      } on ErrorBusqueda catch (e) {
        // Sin red u ocupada: se sigue la próxima vez que se abra la app.
        if (e.pasajero) return;
      } catch (_) {
        // Una respuesta rara no frena a las demás.
      }
      miradas[marca] = fechaIso(_coleccion.hoy);
      await _prefs.setString(clave, jsonEncode(miradas));
      await Future<void>.delayed(pausa);
    }
  }

  Future<void> _codigosDe(Serie s) async {
    for (final t in variantes(s.titulo)) {
      final codigos = codigosDe(
        await _bne.porTitulo(t),
        titulo: t,
        editorial: s.editorial,
        tomoUnico: s.total == 1,
      );
      if (codigos.isNotEmpty) {
        return _coleccion.aprenderIsbns(s.id, codigos);
      }
      await Future<void>.delayed(pausa);
    }
  }

  Future<void> _portadasDe(Serie s) async {
    if (otraEdicion(s.titulo)) return;
    final portadas = await _mangadex.portadas(
      s.titulo,
      mangaUpdatesId: s.mangaUpdatesId,
    );
    if (portadas.isNotEmpty) await _coleccion.guardarPortadas(s.id, portadas);
  }
}
