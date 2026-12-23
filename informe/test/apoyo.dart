import 'dart:async';
import 'dart:convert';

import 'package:hemeroteca/datos/ajustes.dart';
import 'package:hemeroteca/datos/avisos.dart';
import 'package:hemeroteca/datos/caratulas.dart';
import 'package:hemeroteca/datos/coleccion.dart';
import 'package:hemeroteca/datos/nube.dart';
import 'package:hemeroteca/datos/sincronizador.dart';
import 'package:hemeroteca/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

final hoyDePrueba = DateTime(2026, 12, 22, 9);

class AvisadorFalso implements Avisador {
  AvisadorFalso({this.permitir = true});
  final bool permitir;
  final programados = <List<Aviso>>[];

  @override
  Future<bool> pedirPermiso() async => permitir;

  @override
  Future<void> programar(List<Aviso> avisos) async => programados.add(avisos);
}

class Mundo {
  Mundo(this.prefs, {AvisadorFalso? avisador})
    : coleccion = Coleccion(prefs, ahora: () => hoyDePrueba),
      ajustes = Ajustes(prefs),
      avisador = avisador ?? AvisadorFalso();

  final SharedPreferences prefs;
  final Coleccion coleccion;
  final Ajustes ajustes;
  final AvisadorFalso avisador;
  late final sincronizador = Sincronizador(coleccion, prefs);
  Caratulas? caratulas;

  HemerotecaApp get app => HemerotecaApp(
    coleccion: coleccion,
    ajustes: ajustes,
    avisador: avisador,
    sincronizador: sincronizador,
    caratulas: caratulas,
  );

  static Future<Mundo> nuevo({
    Map<String, Object> guardado = const {},
    AvisadorFalso? avisador,
  }) async {
    SharedPreferences.setMockInitialValues(guardado);
    return Mundo(await SharedPreferences.getInstance(), avisador: avisador);
  }
}

/// Una nube en memoria, con el mismo control de revisiones que la de verdad.
class NubeFalsa implements Nube {
  NubeFalsa({this.correo = 'yo@example.com'});

  @override
  String? correo;
  String? copia;
  int revision = 0;
  int escrituras = 0;
  bool sinRed = false;
  String? enlaceA;

  /// Se ejecuta una vez justo antes de guardar, como si se colara otro móvil.
  void Function()? antesDeGuardar;
  final _cambios = StreamController<void>.broadcast();

  @override
  Stream<void> get cambios => _cambios.stream;

  void _red() {
    if (sinRed) throw const ErrorNube('No hay conexión con la nube');
  }

  @override
  Future<(Map<String, dynamic>, int)?> leer() async {
    _red();
    final c = copia;
    return c == null ? null : (jsonDecode(c) as Map<String, dynamic>, revision);
  }

  @override
  Future<bool> crear(Map<String, dynamic> datos) async {
    _red();
    if (copia != null) return false;
    copia = jsonEncode(datos);
    revision = 1;
    escrituras++;
    return true;
  }

  @override
  Future<bool> guardar(Map<String, dynamic> datos, int revision) async {
    _red();
    final colado = antesDeGuardar;
    antesDeGuardar = null;
    colado?.call();
    if (revision != this.revision) return false;
    copia = jsonEncode(datos);
    this.revision++;
    escrituras++;
    return true;
  }

  @override
  Future<void> pedirEnlace(String correo) async {
    _red();
    enlaceA = correo;
  }

  @override
  Future<void> salir() async => correo = null;

  @override
  Future<void> borrarCuenta() async {
    _red();
    copia = null;
    correo = null;
  }
}
