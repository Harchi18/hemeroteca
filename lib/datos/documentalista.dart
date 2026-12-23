import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import 'bne.dart';
import 'coleccion.dart';
import 'red.dart';

/// Se aprende de antemano los códigos de barras de tus series, con calma y en
/// segundo plano. Con ellos el escáner responde al momento y sin cobertura, y
/// se sabe la portada de cada tomo.
class Documentalista {
  Documentalista(
    this._coleccion,
    this._prefs, {
    http.Client? cliente,
    this.pausa = const Duration(seconds: 1),
  }) : _cliente = cliente ?? http.Client() {
    _coleccion.addListener(_programar);
  }

  static const _clave = 'codigosMirados';

  /// Salen tomos nuevos: cada tanto se vuelve a mirar.
  static const _cada = 21;

  final Coleccion _coleccion;
  final SharedPreferences _prefs;
  final http.Client _cliente;
  final Duration pausa;
  late final _bne = BibliotecaNacional(cliente: _cliente);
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
      await _repasar();
    } finally {
      _ocupado = false;
    }
  }

  Future<void> _repasar() async {
    final miradas = <String, String>{};
    try {
      miradas.addAll(
        (jsonDecode(_prefs.getString(_clave) ?? '{}') as Map)
            .cast<String, String>(),
      );
    } on FormatException {
      // Se empieza de cero.
    }
    for (final s in _coleccion.series) {
      if (_cerrado) return;
      // De las del catálogo ya se saben.
      if (_coleccion.catalogo.fichaDe(s)?.isbns.isNotEmpty ?? false) continue;
      // Si cambias el título o la editorial, se mira otra vez.
      final marca = '${s.id} ${s.titulo} ${s.editorial}';
      final cuando = DateTime.tryParse(miradas[marca] ?? '');
      if (cuando != null && -diasHasta(cuando, _coleccion.hoy) < _cada) {
        continue;
      }
      try {
        await _codigosDe(s);
      } on ErrorBusqueda catch (e) {
        // Sin red u ocupada: se sigue la próxima vez que se abra la app.
        if (e.pasajero) return;
      } catch (_) {
        // Una respuesta rara no frena a las demás.
      }
      miradas[marca] = fechaIso(_coleccion.hoy);
      await _prefs.setString(_clave, jsonEncode(miradas));
      await Future<void>.delayed(pausa);
    }
  }

  Future<void> _codigosDe(Serie s) async {
    // Solo por el título entero: «Boruto» no es «Boruto: Two Blue Vortex».
    final codigos = codigosDe(
      await _bne.porTitulo(s.titulo),
      titulo: s.titulo,
      editorial: s.editorial,
      tomoUnico: s.total == 1,
    );
    if (codigos.isNotEmpty) await _coleccion.aprenderIsbns(s.id, codigos);
  }
}
