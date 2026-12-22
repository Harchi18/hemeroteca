import 'package:hemeroteca/datos/ajustes.dart';
import 'package:hemeroteca/datos/avisos.dart';
import 'package:hemeroteca/datos/coleccion.dart';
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

  HemerotecaApp get app => HemerotecaApp(
    coleccion: coleccion,
    ajustes: ajustes,
    avisador: avisador,
  );

  static Future<Mundo> nuevo({
    Map<String, Object> guardado = const {},
    AvisadorFalso? avisador,
  }) async {
    SharedPreferences.setMockInitialValues(guardado);
    return Mundo(await SharedPreferences.getInstance(), avisador: avisador);
  }
}
