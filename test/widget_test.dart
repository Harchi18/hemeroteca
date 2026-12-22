import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/libros.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/pantallas/escaner.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo.dart';

void main() {
  testWidgets('añadir una serie y comprar el siguiente tomo', (t) async {
    final m = await Mundo.nuevo();
    await t.pumpWidget(m.app);
    expect(find.text('Aún no hay series'), findsOneWidget);

    await t.tap(find.text('Añadir manga'));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir a mano'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Prueba');
    final tomos = find.widgetWithText(TextFormField, 'Tomos que tienes');
    await t.enterText(tomos, 'x');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(m.coleccion.series, isEmpty);
    expect(find.textContaining('No entiendo'), findsOneWidget);

    await t.enterText(tomos, '1-14');
    await t.pumpAndSettle();
    expect(find.textContaining('No entiendo'), findsNothing);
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

  testWidgets('un doble toque no compra dos tomos', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(m.app);
    final boton = find.byIcon(Icons.check_circle_outline);
    await t.tap(boton);
    await t.pump();
    await t.tap(boton);
    await t.pumpAndSettle();
    expect(m.coleccion.porId('1')!.tengo, {1, 2});
  });

  testWidgets('marcar tomos en la cuadrícula', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(m.app);
    await t.tap(find.text('Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.text('2'));
    await t.longPress(find.text('1'));
    await t.pumpAndSettle();
    expect(c.porId('1')!.tengo, {1, 2});
    expect(c.porId('1')!.leidos, {1});

    await t.tap(find.text('1'));
    await t.pumpAndSettle();
    expect(c.porId('1')!.tengo, {2});
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(c.porId('1')!.tengo, {1, 2});
  });

  testWidgets('el escáner propone, aprende y se deja corregir', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResultadoEscaneo(
            coleccion: c,
            isbn: '9780000000002',
            buscar: (_, series) async => interpretar('Prueba nº 1', series),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Parece «Prueba nº 1».'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('Ya lo tienes'), findsOneWidget);

    await t.tap(find.text('No es este tomo'));
    await t.pumpAndSettle();
    expect(find.text('No conozco este tomo'), findsOneWidget);
    expect(c.buscarIsbn('9780000000002'), isNull);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('Elige la serie'), findsOneWidget);
  });

  testWidgets('entrar en la nube y salir', (t) async {
    final m = await Mundo.nuevo();
    final nube = NubeFalsa(correo: null);
    m.sincronizador.conectar(nube);
    addTearDown(m.sincronizador.dispose);
    await t.pumpWidget(m.app);
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    final boton = find.text('Enviarme el enlace');
    await t.enterText(find.widgetWithText(TextField, 'Tu correo'), 'mal');
    await t.tap(boton);
    await t.pumpAndSettle();
    expect(find.text('Escribe un correo válido'), findsOneWidget);
    expect(nube.enlaceA, isNull);

    await t.enterText(
      find.widgetWithText(TextField, 'Tu correo'),
      'yo@example.com',
    );
    await t.pumpAndSettle();
    await t.tap(boton);
    await t.pumpAndSettle();
    expect(nube.enlaceA, 'yo@example.com');
    expect(find.textContaining('Ábrelo en este móvil'), findsOneWidget);

    nube.correo = 'yo@example.com';
    await m.sincronizador.sincronizar();
    await t.pumpAndSettle();
    expect(find.text('Conectado como yo@example.com'), findsOneWidget);
    expect(find.textContaining('Al día'), findsOneWidget);
    await t.tap(find.text('Cerrar sesión'));
    await t.pumpAndSettle();
    expect(find.textContaining('Conectado como'), findsNothing);
  });

  test('el escáner solo hace caso a los ISBN', () {
    expect(isbnDe(['2000000000001', '9788467900000']), '9788467900000');
    expect(isbnDe(['9771234567003', '8432715025221']), isNull);
  });

  testWidgets('añadir un anime a mano y contar episodios', (t) async {
    final m = await Mundo.nuevo();
    await t.pumpWidget(m.app);
    await t.tap(find.text('Anime'));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir anime'));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir a mano'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Título'), 'Prueba');
    await t.tap(find.text('Viendo'));
    await t.enterText(
      find.widgetWithText(TextFormField, 'Episodios vistos'),
      '11',
    );
    await t.enterText(find.widgetWithText(TextFormField, 'Total'), '12');
    await t.ensureVisible(find.text('Guardar'));
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('11 de 12 episodios'), findsOneWidget);

    await t.tap(find.byTooltip('He visto el episodio 12'));
    await t.pumpAndSettle();
    expect(m.coleccion.animes.single.estado, EstadoAnime.vista);

    await t.tap(find.text('Pelis'));
    await t.pumpAndSettle();
    expect(find.text('Nada con estos filtros'), findsOneWidget);
  });

  testWidgets('los avisos se encienden solo con permiso', (t) async {
    for (final permitir in [false, true]) {
      final m = await Mundo.nuevo(avisador: AvisadorFalso(permitir: permitir));
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: m.app));
      await t.tap(find.text('Próximos'));
      await t.pumpAndSettle();
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(m.ajustes.avisos, permitir);
    }
  });

  testWidgets('«Deshacer» se quita solo', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(m.app);
    await t.tap(find.byTooltip('Ya he comprado el 2'));
    await t.pumpAndSettle();
    expect(find.text('Deshacer'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    expect(find.text('Deshacer'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Deshacer'), findsNothing);
  });

  testWidgets('las pantallas vacías caben con la letra al doble', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final m = await Mundo.nuevo();
    await t.pumpWidget(m.app);
    for (final p in ['Manga', 'Próximos', 'Comprar', 'Anime']) {
      await t.tap(find.text(p));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: p);
    }
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('cabe en un móvil estrecho con la letra al doble', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final m = await Mundo.nuevo();
    await m.coleccion.poner(
      Serie(
        id: '1',
        titulo: 'Una serie con un título larguísimo que no cabe',
        editorial: 'Una editorial',
        tengo: {for (var i = 1; i < 105; i++) i}..remove(100),
        lanzamientos: [
          Lanzamiento(tomo: 105, fecha: DateTime(2027, 1, 15), manual: true),
        ],
      ),
    );
    await m.coleccion.ponerAnime(
      const Anime(
        id: '1',
        titulo: 'Otro título larguísimo para el anime',
        estado: EstadoAnime.viendo,
        vistos: 1000,
        episodios: 1100,
        nota: 10,
      ),
    );
    await t.pumpWidget(m.app);
    for (final p in ['Manga', 'Anime', 'Próximos', 'Comprar']) {
      await t.tap(find.text(p));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: p);
    }
    await t.tapAt(
      t.getTopLeft(find.textContaining('Una serie')).translate(8, 8),
    );
    await t.pumpAndSettle();
    expect(find.byTooltip('Editar serie'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('la viñeta de completar se puede saltar y se quita', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.poner(
      const Serie(id: '1', titulo: 'Prueba', tengo: {1}, total: 2),
    );
    await t.pumpWidget(m.app);
    await t.tap(find.byTooltip('Ya he comprado el 2'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('¡COMPLETA!'), findsWidgets);
    await t.tapAt(const Offset(200, 300));
    await t.pumpAndSettle();
    expect(find.text('¡COMPLETA!'), findsNothing);
    expect(find.text('Las tienes todas completas'), findsOneWidget);
    // Y la app sigue respondiendo.
    await t.tap(find.text('Manga'));
    await t.pumpAndSettle();
    expect(find.text('Mi manga'), findsOneWidget);
  });

  testWidgets('una fila que se va de pantalla no se queda sellada', (t) async {
    final m = await Mundo.nuevo();
    for (var i = 10; i < 40; i++) {
      await m.coleccion.poner(
        Serie(id: '$i', titulo: 'Serie $i', tengo: const {1}),
      );
    }
    await t.pumpWidget(m.app);
    await t.tap(find.byTooltip('Ya he comprado el 2').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.drag(find.byType(ListView), const Offset(0, -2500));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, 5000));
    await t.pumpAndSettle();
    expect(find.byTooltip('Ya he comprado el 3'), findsOneWidget);
  });

  testWidgets('con menos movimiento todo funciona sin efectos', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final m = await Mundo.nuevo();
    await m.coleccion.poner(
      const Serie(id: '1', titulo: 'Prueba', tengo: {1}, total: 2),
    );
    await t.pumpWidget(m.app);
    await t.tap(find.byTooltip('Ya he comprado el 2'));
    await t.pumpAndSettle();
    expect(find.text('¡COMPLETA!'), findsNothing);
    expect(m.coleccion.porId('1')!.completa, isTrue);
  });
}
