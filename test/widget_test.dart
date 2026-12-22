import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/coleccion.dart';
import 'package:hemeroteca/main.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/pantallas/escaner.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Coleccion> nueva() async {
  SharedPreferences.setMockInitialValues({});
  return Coleccion(
    await SharedPreferences.getInstance(),
    ahora: () => DateTime(2026, 12, 22),
  );
}

void main() {
  testWidgets('añadir una serie y comprar el siguiente tomo', (t) async {
    final c = await nueva();
    await t.pumpWidget(HemerotecaApp(coleccion: c));
    expect(find.text('Aún no hay series'), findsOneWidget);

    await t.tap(find.text('Añadir serie'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Prueba');
    final tomos = find.widgetWithText(TextFormField, 'Tomos que tienes');
    await t.enterText(tomos, 'x');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(c.series, isEmpty);

    await t.enterText(tomos, '1-14');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);

    await t.tap(find.byTooltip('Ya he comprado el 15'));
    await t.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets('marcar tomos en la cuadrícula', (t) async {
    final c = await nueva();
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(HemerotecaApp(coleccion: c));
    await t.tap(find.text('Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.text('2'));
    await t.longPress(find.text('1'));
    await t.pumpAndSettle();
    expect(c.porId('1')!.tengo, {1, 2});
    expect(c.porId('1')!.leidos, {1});
  });

  testWidgets('el escáner aprende y luego reconoce', (t) async {
    final c = await nueva();
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    Widget hoja() => MaterialApp(
      home: Scaffold(
        body: ResultadoEscaneo(
          key: UniqueKey(),
          coleccion: c,
          isbn: '9780000000002',
        ),
      ),
    );
    await t.pumpWidget(hoja());
    expect(find.text('Tomo nuevo para la app'), findsOneWidget);
    await c.recordarIsbn('1', 1, '9780000000002');
    await t.pumpWidget(hoja());
    expect(find.text('Ya lo tienes'), findsOneWidget);
  });

  test('la colección se guarda, se exporta y se restaura', () async {
    final c = await nueva();
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1, 2}));
    final otra = Coleccion(await SharedPreferences.getInstance());
    expect(otra.totalTomos, 2);

    final copia = c.exportar();
    await c.quitar('1');
    expect(await c.importar(copia), 1);
    for (final mala in ['hola', '{}', '{"version":1,"series":[{}]}']) {
      await expectLater(c.importar(mala), throwsFormatException);
    }
    expect(c.totalTomos, 2);
  });
}
