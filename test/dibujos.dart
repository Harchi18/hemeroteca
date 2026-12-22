import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/imagen_guardada.dart';
import 'package:hemeroteca/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Las letras de verdad: sin esto, las pruebas pintan cuadraditos.
Future<void> cargarLetras() async {
  final raiz = Platform.environment['FLUTTER_ROOT']!;
  Future<void> familia(String nombre, List<String> archivos) async {
    final cargador = FontLoader(nombre);
    for (final a in archivos) {
      final bytes = File(a).readAsBytesSync();
      cargador.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await cargador.load();
  }

  final material = '$raiz/bin/cache/artifacts/material_fonts';
  await familia('Roboto', [
    for (final p in ['Regular', 'Medium', 'Bold', 'Black'])
      '$material/Roboto-$p.ttf',
  ]);
  await familia('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  await familia(letraRotulo, ['recursos/DelaGothicOne.ttf']);
}

/// Dibuja una portada inventada y devuelve su dirección, lista para usarla
/// como carátula. No reproduce ninguna obra.
Future<String> dibujarPortada(WidgetTester t, String titulo) async {
  final url = 'https://kitsu.app/prueba/${titulo.hashCode}.png';
  final azar = Random(titulo.codeUnits.fold<int>(7, (a, b) => a * 31 + b));
  await t.runAsync(() async {
    const w = 400.0;
    const h = 600.0;
    final grabador = ui.PictureRecorder();
    final c = Canvas(grabador);
    final tono = azar.nextDouble() * 360;
    Color color(double giro, double s, double l) =>
        HSLColor.fromAHSL(1, (tono + giro) % 360, s, l).toColor();
    c.drawRect(
      const Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), [
          color(0, 0.6, 0.82),
          color(40, 0.65, 0.5),
        ]),
    );
    final astro = Offset(90 + azar.nextDouble() * 220, 250);
    c.drawCircle(astro, 105, Paint()..color = color(180, 0.75, 0.62));
    for (var y = 0; y < 26; y++) {
      for (var x = 0; x < 18; x++) {
        final p = Offset(x * 24.0 + (y.isOdd ? 12 : 0), y * 24.0);
        final r = 7 * (p.dy / h);
        c.drawCircle(
          p,
          r,
          Paint()..color = color(0, 0.5, 0.25).withValues(alpha: 0.22),
        );
      }
    }
    for (var capa = 0; capa < 3; capa++) {
      final base = 330.0 + capa * 85;
      final monte = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 20) {
        monte.lineTo(
          x,
          base + sin(x / (50 + capa * 25) + azar.nextDouble() * 0.25) * 32,
        );
      }
      monte
        ..lineTo(w, h)
        ..close();
      c.drawPath(monte, Paint()..color = color(20, 0.5, 0.36 - capa * 0.1));
    }
    final letras = TextPainter(
      text: TextSpan(
        text: titulo,
        style: const TextStyle(
          fontFamily: letraRotulo,
          fontSize: 46,
          height: 1.05,
          color: tinta,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 4,
    )..layout(maxWidth: w - 48);
    letras.paint(c, const Offset(24, 26));
    final imagen = await grabador.endRecording().toImage(
      w.toInt(),
      h.toInt(),
    );
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    ImagenGuardada.deMentira[url] = datos!.buffer.asUint8List();
  });
  return url;
}

/// Espera a que se descodifiquen las carátulas que hay en pantalla.
Future<void> verPortadas(WidgetTester t) async {
  for (var i = 0; i < 2; i++) {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump();
  }
}
