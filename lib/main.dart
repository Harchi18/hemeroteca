import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'datos/ajustes.dart';
import 'datos/avisos.dart';
import 'datos/caratulas.dart';
import 'datos/catalogo.dart';
import 'datos/coleccion.dart';
import 'datos/documentalista.dart';
import 'datos/fotos.dart';
import 'datos/kitsu.dart';
import 'datos/nube.dart';
import 'datos/programador_avisos.dart';
import 'datos/sincronizador.dart';
import 'datos/tmdb.dart';
import 'pantallas/inicio.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Dela Gothic One',
    ], await rootBundle.loadString('recursos/DelaGothicOne-OFL.txt'));
  });
  final prefs = await SharedPreferences.getInstance();
  final coleccion = Coleccion(prefs);
  final ajustes = Ajustes(prefs);
  final avisador = AvisadorAndroid();
  final programador = ProgramadorAvisos(coleccion, ajustes, avisador);
  await coleccion.usarCatalogo(await Catalogo.local(prefs));

  final sincronizador = Sincronizador(coleccion, prefs);
  final caratulas = Caratulas(coleccion, prefs);
  final documentalista = Documentalista(coleccion, prefs);
  await Fotos.preparar();

  DateTime? ultimaVez;
  Future<void>? enCurso;
  Future<void> buscarNovedades() async {
    final ahora = DateTime.now();
    if (ultimaVez != null && ahora.difference(ultimaVez!).inHours < 6) return;
    final nuevo = await Catalogo.descargar(prefs, coleccion.catalogo);
    if (nuevo != null) await coleccion.usarCatalogo(nuevo);
    final kitsu = Kitsu();
    final tmdb = ajustes.claveTmdb.isEmpty ? null : Tmdb(ajustes.claveTmdb);
    final acabado = await coleccion.actualizarAnimes(
      (a) => a.kitsuId != null ? kitsu : tmdb,
    );
    // Si algo ha fallado, se vuelve a probar al abrir.
    if (nuevo != null && acabado) ultimaVez = ahora;
    kitsu.cerrar();
    tmdb?.cerrar();
    await programador.programar();
  }

  Future<void> ponerAlDia() async {
    unawaited(sincronizador.sincronizar());
    unawaited(caratulas.revisar().whenComplete(documentalista.revisar));
    // Abrir la app y volver a ella en seguida no pregunta dos veces.
    await (enCurso ??= buscarNovedades().whenComplete(() => enCurso = null));
  }

  runApp(
    HemerotecaApp(
      coleccion: coleccion,
      ajustes: ajustes,
      avisador: avisador,
      sincronizador: sincronizador,
      caratulas: caratulas,
      alVolver: ponerAlDia,
    ),
  );
  // Después de pintar: sin cobertura la app tiene que abrir igual de rápido.
  unawaited(ponerAlDia());
  try {
    sincronizador.conectar(await NubeSupabase.abrir());
  } catch (_) {
    // Sin nube la app funciona igual.
  }
}

class HemerotecaApp extends StatelessWidget {
  const HemerotecaApp({
    super.key,
    required this.coleccion,
    required this.ajustes,
    required this.avisador,
    required this.sincronizador,
    this.caratulas,
    this.alVolver,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;
  final Avisador avisador;
  final Sincronizador sincronizador;
  final Caratulas? caratulas;

  /// Se llama cada vez que la app vuelve a primer plano.
  final VoidCallback? alVolver;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hemeroteca',
    debugShowCheckedModeBanner: false,
    theme: tema(Brightness.light),
    darkTheme: tema(Brightness.dark),
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Inicio(
      coleccion: coleccion,
      ajustes: ajustes,
      avisador: avisador,
      sincronizador: sincronizador,
      caratulas: caratulas,
      alVolver: alVolver,
    ),
  );
}
