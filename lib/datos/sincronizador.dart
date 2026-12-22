import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/fusion.dart';
import 'coleccion.dart';
import 'nube.dart';

/// Mantiene igual la colección del móvil y la copia de la nube.
///
/// Es opcional: sin sesión no hace nada y la app funciona igual.
class Sincronizador extends ChangeNotifier {
  Sincronizador(this._coleccion, this._prefs) {
    // Si no se pudo leer lo guardado, la colección está vacía por un fallo, no
    // porque se haya borrado. Sin base, la nube la rellena en vez de vaciarse.
    if (_coleccion.lecturaFallida) _prefs.remove(_claveBase);
    _coleccion.addListener(_pronto);
  }

  static const _claveBase = 'nube_base';
  static const _claveUsuario = 'nube_usuario';
  static const _claveCuando = 'nube_cuando';
  static const espera = Duration(seconds: 4);

  final Coleccion _coleccion;
  final SharedPreferences _prefs;
  Nube? _nube;
  StreamSubscription<void>? _escucha;
  Timer? _temporizador;
  Future<void>? _enCurso;
  bool _aplicando = false;
  bool _pendiente = false;

  bool get disponible => _nube != null;
  String? get correo => _nube?.correo;
  bool get trabajando => _enCurso != null;

  /// Por qué falló la última vez, o null si fue bien.
  String? error;

  DateTime? get ultimaVez =>
      DateTime.tryParse(_prefs.getString(_claveCuando) ?? '');

  void conectar(Nube nube) {
    _nube = nube;
    _escucha = nube.cambios.listen(
      (_) {
        notifyListeners();
        sincronizar();
      },
      onError: (Object e) {
        if (correo != null) return;
        error = '$e';
        notifyListeners();
      },
    );
    notifyListeners();
    sincronizar();
  }

  /// Espera un poco: marcar diez tomos seguidos es una subida, no diez.
  void _pronto() {
    if (_aplicando || correo == null) return;
    _temporizador?.cancel();
    _temporizador = Timer(espera, () {
      // Si hay una en marcha puede no incluir este cambio: habrá otra después.
      if (trabajando) {
        _pendiente = true;
      } else {
        sincronizar();
      }
    });
  }

  /// Si ya hay una en marcha, devuelve esa.
  Future<void> sincronizar() {
    if (correo == null) return Future.value();
    return _enCurso ??= _sincronizar().whenComplete(() {
      _enCurso = null;
      notifyListeners();
      if (_pendiente) {
        _pendiente = false;
        _pronto();
      }
    });
  }

  Future<void> _sincronizar() async {
    notifyListeners();
    _temporizador?.cancel();
    final nube = _nube!;
    try {
      if (cuentaDistinta) return;
      if (_prefs.getString(_claveUsuario) != correo) {
        await _prefs.remove(_claveBase);
        await _prefs.setString(_claveUsuario, correo!);
      }
      // Si otro móvil guarda a la vez, se vuelve a leer y a fusionar.
      for (var intento = 0; intento < 4; intento++) {
        if (await _intento(nube)) {
          error = null;
          await _prefs.setString(
            _claveCuando,
            _coleccion.hoy.toIso8601String(),
          );
          return;
        }
      }
      error = 'Otro móvil está guardando a la vez';
    } on ErrorNube catch (e) {
      error = e.mensaje;
    } on FormatException catch (e) {
      // No se toca una copia que esta versión no entiende.
      error = e.message;
    }
  }

  /// La colección de este móvil viene de otra cuenta. No se mezcla sin permiso.
  bool get cuentaDistinta {
    final antes = _prefs.getString(_claveUsuario);
    return correo != null &&
        antes != null &&
        antes != correo &&
        _coleccion.numeroDeSeries + _coleccion.numeroDeAnimes > 0;
  }

  Future<void> juntarConEstaCuenta() async {
    await _olvidar();
    await sincronizar();
  }

  Future<bool> _intento(Nube nube) async {
    final leido = await nube.leer();
    // A partir de aquí no se espera nada hasta aplicar la fusión: así no se
    // cuela ningún toque del usuario entre medias.
    final mia = sinCatalogo(_coleccion.datos);
    if (leido == null) {
      if (!await nube.crear(Coleccion.escribir(mia))) return false;
      await _guardarBase(mia);
      return true;
    }
    final (json, revision) = leido;
    final otra = sinCatalogo(Coleccion.leer(jsonEncode(json)));
    final junta = fusionar(base: _base(), mia: mia, otra: otra);
    if (!mismosDatos(junta, mia)) {
      _aplicando = true;
      final guardado = _coleccion.sustituir(junta);
      _aplicando = false;
      await guardado;
    }
    // Lo de la nube ya está en este móvil, así que es el punto común aunque
    // ahora falle la subida. Tiene que ir después de guardar la colección: al
    // revés, un corte a mitad parecería un borrado.
    await _guardarBase(otra);
    if (!mismosDatos(junta, otra) &&
        !await nube.guardar(Coleccion.escribir(junta), revision)) {
      return false;
    }
    await _guardarBase(junta);
    return true;
  }

  Datos _base() {
    final texto = _prefs.getString(_claveBase);
    if (texto == null) return sinDatos;
    try {
      return Coleccion.leer(texto);
    } on FormatException {
      return sinDatos;
    }
  }

  Future<void> _guardarBase(Datos d) =>
      _prefs.setString(_claveBase, jsonEncode(Coleccion.escribir(d)));

  Future<void> pedirEnlace(String correo) => _nube!.pedirEnlace(correo);

  /// Se guarda por dónde iba: al volver a entrar, lo que se borre mientras
  /// tanto en otro móvil sigue borrado.
  Future<void> salir() async {
    await _enCurso;
    await _nube!.salir();
    error = null;
    await _prefs.remove(_claveCuando);
    notifyListeners();
  }

  /// Borra la cuenta y la copia de la nube. Lo del móvil se queda.
  Future<void> borrarCuenta() async {
    await _enCurso;
    await _nube!.borrarCuenta();
    await _olvidar();
  }

  Future<void> _olvidar() async {
    error = null;
    for (final c in [_claveBase, _claveUsuario, _claveCuando]) {
      await _prefs.remove(c);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _escucha?.cancel();
    _coleccion.removeListener(_pronto);
    super.dispose();
  }
}
