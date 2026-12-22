import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'datos/catalogo.dart';
import 'datos/coleccion.dart';
import 'pantallas/inicio.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final coleccion = Coleccion(await SharedPreferences.getInstance());
  runApp(HemerotecaApp(coleccion: coleccion));
  // Después de pintar: sin cobertura la app tiene que abrir igual de rápido.
  unawaited(Catalogo.cargar().then(coleccion.aplicarCatalogo));
}

class HemerotecaApp extends StatelessWidget {
  const HemerotecaApp({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hemeroteca',
    debugShowCheckedModeBanner: false,
    theme: tema(Brightness.light),
    darkTheme: tema(Brightness.dark),
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Inicio(coleccion: coleccion),
  );
}
