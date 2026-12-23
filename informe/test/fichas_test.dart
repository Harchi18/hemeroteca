import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/bne.dart';
import 'package:hemeroteca/datos/catalogo.dart';
import 'package:hemeroteca/datos/documentalista.dart';
import 'package:hemeroteca/datos/libros.dart';
import 'package:hemeroteca/datos/manga_updates.dart';
import 'package:hemeroteca/datos/imagen_guardada.dart';
import 'package:hemeroteca/modelo/estadisticas.dart';
import 'package:hemeroteca/modelo/ficha_tomo.dart';
import 'package:hemeroteca/modelo/fusion.dart';
import 'package:hemeroteca/modelo/lista.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/pantallas/elegir_tomos.dart';
import 'package:hemeroteca/pantallas/escaner.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'apoyo.dart';

String _registro(List<(String, Map<String, String>)> campos) =>
    '''
<recordData><record xmlns="http://www.loc.gov/MARC21/slim">
${[
      for (final (tag, partes) in campos) '<datafield tag="$tag" ind1=" " ind2=" ">'
            '${[for (final e in partes.entries) '<subfield code="${e.key}">${e.value}</subfield>'].join()}'
            '</datafield>',
    ].join('\n')}
</record></recordData>''';

http.Response _bne(List<String> registros) => http.Response.bytes(
  utf8.encode(
    '<?xml version="1.0"?><searchRetrieveResponse '
    'xmlns="http://www.loc.gov/zing/srw/"><records>'
    '${registros.join()}</records></searchRetrieveResponse>',
  ),
  200,
);

final _entera = _registro([
  ('020', {'a': '978-84-679-0000-2', 'q': '(v. 01)'}),
  ('020', {'a': '9780000000019', 'q': 'v. 2'}),
  ('245', {'a': 'Kagura bachi /', 'c': 'Alguien'}),
  ('260', {'b': 'Planeta Cómic,', 'c': '[2024]-'}),
  ('655', {'a': 'Mangas'}),
]);
final _suelta = _registro([
  ('020', {'a': '9780000000026'}),
  ('245', {'a': 'Kiyoshi, el exorcista volumen 2'}),
  ('264', {'b': 'Distrito Manga', 'c': '2025'}),
]);

void main() {
  group('Biblioteca Nacional', () {
    test('lee los tomos de un registro entero y de uno suelto', () async {
      final bne = BibliotecaNacional(
        cliente: MockClient((_) async => _bne([_entera, _suelta])),
      );
      final [a, b] = await bne.porTitulo('da igual');
      expect(
        (a.titulo, a.editorial, a.anio),
        ('Kagura bachi', 'Planeta Cómic', 2024),
      );
      expect(a.codigos, {'9788467900002': 1, '9780000000019': 2});
      expect(
        (b.titulo, b.editorial),
        ('Kiyoshi, el exorcista', 'Distrito Manga'),
      );
      expect(b.codigos, {'9780000000026': 2});
    });

    test('separa el número de tomo del título', () {
      for (final (texto, titulo, tomo) in [
        ('Naruto nº 32 /', 'Naruto', 32),
        ('Naruto, Vol. 03', 'Naruto', 3),
        ('Naruto. Tomo 4 de 72', 'Naruto', 4),
        ('Eyeshield 21', 'Eyeshield 21', null),
        ('20th Century Boys', '20th Century Boys', null),
      ]) {
        expect(separarTomo(texto), (titulo, tomo), reason: texto);
      }
    });

    test('un tomo escaneado encuentra su serie, no la de otra casa', () {
      const e = EdicionBne(
        titulo: 'Berserk',
        editorial: 'Panini Manga',
        codigos: {'1': 5},
      );
      const otra = Serie(id: 'o', titulo: 'Berserk', editorial: 'Norma');
      const mia = Serie(id: 'm', titulo: 'Berserk', editorial: 'Panini');
      expect(pistaDe(e, '1', [otra]).serie, isNull);
      final p = pistaDe(e, '1', [otra, mia]);
      expect((p.serie?.id, p.tomo), ('m', 5));
    });

    test('junta los registros sueltos de una edición', () {
      EdicionBne tomo(int n) => EdicionBne(
        titulo: 'Kiyoshi, el exorcista',
        editorial: 'Distrito Manga',
        codigos: {'$n': n},
      );
      final r = mangasDe('kiyoshi', [tomo(2), tomo(1)]);
      expect(r.single.portadas.keys, isEmpty);
      expect(r.single.editorial, 'Distrito Manga');
    });
  });

  test('el subtítulo distingue series', () async {
    String registro(String a, String? b, String isbn) => _registro([
      ('020', {'a': isbn, 'q': 'v. 1'}),
      ('245', {'a': a, 'b': ?b}),
      ('264', {'b': 'Planeta Cómic'}),
      ('655', {'a': 'Mangas'}),
    ]);
    final bne = BibliotecaNacional(
      cliente: MockClient(
        (_) async => _bne([
          registro('Boruto /', null, '9788467900002'),
          registro('Boruto :', 'two blue vortex /', '9780000000019'),
        ]),
      ),
    );
    final todas = await bne.porTitulo('boruto');
    Map<String, int> de(String titulo) => codigosDe(
      todas,
      titulo: titulo,
      editorial: 'Planeta',
      tomoUnico: false,
    );
    expect(de('Boruto').keys, ['9788467900002']);
    expect(de('Boruto: Two Blue Vortex').keys, ['9780000000019']);
    // Y el libro de una no es de la otra.
    const mia = Serie(id: '1', titulo: 'Boruto', editorial: 'Planeta');
    expect(pistaDe(todas.last, '9780000000019', [mia]).serie, isNull);
  });

  test('una serie con otro nombre recibe su ficha del catálogo', () async {
    final c = (await Mundo.nuevo()).coleccion;
    await c.poner(const Serie(id: '1', titulo: 'Ajin', tengo: {1}));
    await c.usarCatalogo(
      const Catalogo([
        FichaCatalogo(
          titulo: 'Ajin: Semihumano',
          alias: ['Ajin'],
          editorial: 'Norma',
          publicados: 17,
          isbns: {'9788467900002': 2},
        ),
      ]),
    );
    expect(c.porId('1')!.publicados, 17);
    expect(c.serieComo('Ajin: Semihumano', 'Norma')!.id, '1');
    final p = buscarEnCatalogo('9788467900002', c.catalogo, c.series);
    expect((p!.serie!.id, p.tomo), ('1', 2));
  });

  test('las cifras del código tienen que cuadrar', () {
    expect(isbnValido('9791387779290'), isTrue);
    expect(isbnValido('9791387779291'), isFalse);
    expect(isbnValido('9771234567003'), isFalse);
  });

  test('se aprende los códigos una vez y con ellos las portadas', () async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.poner(
      const Serie(id: '1', titulo: 'Kagura Bachi', tengo: {1}, cartel: 'jp'),
    );
    var peticiones = 0;
    final d = Documentalista(
      c,
      m.prefs,
      pausa: Duration.zero,
      cliente: MockClient((r) async {
        peticiones++;
        return _bne([_entera, _suelta]);
      }),
    );
    addTearDown(d.dispose);
    await d.revisar();
    expect(c.buscarIsbn('9780000000019')!.tomo, 2);
    const primera =
        'https://imagessl2.casadellibro.com/a/l/s7/02/9788467900002.webp';
    expect(c.porId('1')!.caratula, primera);
    expect(direccionCaratula(primera), primera);
    await d.revisar();
    expect(peticiones, 1);

    // La que elige el usuario manda.
    await c.ponerCaratula('1', 'mia', null, mia: true);
    expect(c.porId('1')!.caratula, 'mia');
  });

  test('solo se enseñan los tomos que hay en España', () {
    const s = Serie(id: '1', titulo: 'X', tengo: {1, 2}, total: 30);
    expect(s.tomosVisibles, 30);
    expect(s.copia(publicados: () => 7).tomosVisibles, 7);
    expect(
      s
          .copia(
            publicados: () => 7,
            lanzamientos: [Lanzamiento(tomo: 8, fecha: DateTime(2027))],
          )
          .tomosVisibles,
      8,
    );
  });

  test('el catálogo trae códigos, y corregir uno no lo pisa', () async {
    final c = (await Mundo.nuevo()).coleccion;
    await c.usarCatalogo(
      Catalogo.desdeTexto(
        '{"version":1,"series":[{"titulo":"X","editorial":"Una",'
        '"publicados":2,"isbns":{"1":["9788467900002"]}}]}',
      ),
    );
    await c.poner(const Serie(id: '1', titulo: 'X', tengo: {1}));
    expect(c.buscarIsbn('9788467900002')!.tomo, 1);
    expect(c.porId('1')!.caratula, contains('9788467900002'));
    expect(c.exportar(), isNot(contains('9788467900002')));
    await c.recordarIsbn('1', 2, '9788467900002');
    expect(c.buscarIsbn('9788467900002')!.tomo, 2);
  });

  testWidgets('sin saber los de aquí, nunca más que en Japón', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: ElegirTomos(
          manga: const MangaEncontrado(titulo: 'X'),
          total: Future.value(3),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('No sé cuántos'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsNothing);
  });

  testWidgets('al añadir salen los de España, no los de Japón', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: ElegirTomos(
          manga: const MangaEncontrado(titulo: 'X', publicados: 7),
          total: Future.value(20),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('En España han salido 7 tomos.'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('8'), findsNothing);

    await t.pumpWidget(
      MaterialApp(
        home: ElegirTomos(
          key: UniqueKey(),
          manga: const MangaEncontrado(titulo: 'X'),
          enEspana: Future.value(
            const MangaEncontrado(titulo: 'X', portadas: {1: 'a', 14: 'b'}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('No sé cuántos'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Tomo 14,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Tomo 15,')), findsNothing);
  });

  group('fichas de tomo', () {
    test('comprar apunta el día y deshacer lo deja como estaba', () async {
      final c = (await Mundo.nuevo()).coleccion;
      await c.poner(const Serie(id: '1', titulo: 'X', tengo: {1}, quiero: {2}));
      final antes = c.porId('1')!;
      await c.marcar('1', 2, tengo: true, comprado: true);
      expect(c.porId('1')!.quiero, isEmpty);
      expect(c.porId('1')!.fichas[2]!.comprado, DateTime(2026, 12, 22));
      await c.restaurarTomo(antes, 2);
      expect(c.porId('1')!.aJson(), antes.aJson());
    });

    test('los precios se escriben como aquí', () {
      expect(leerPrecio('9,95 €'), 9.95);
      expect(leerPrecio('nada'), isNull);
      expect(escribirPrecio(9.5), '9,50 €');
      expect(escribirPrecio(12), '12 €');
    });

    test('cada móvil cambia una cosa del mismo tomo: valen las dos', () {
      Serie con(FichaTomo f, {Set<int> quiero = const {}}) =>
          Serie(id: '1', titulo: 'X', fichas: {1: f}, quiero: quiero);
      Datos d(Serie s) => ([s], const [], const []);
      final r = fusionar(
        base: d(con(const FichaTomo(precio: 8))),
        mia: d(con(const FichaTomo(precio: 8, nota: 9), quiero: {3})),
        otra: d(con(const FichaTomo(precio: 10), quiero: {4})),
      ).$1.single;
      expect((r.fichas[1]!.precio, r.fichas[1]!.nota), (10, 9));
      expect(r.quiero, {3, 4});
    });

    test('la serie que cambia de id sigue en su lista', () {
      const l = Lista(id: 'l', nombre: 'Favoritos', series: {'a'});
      final r = fusionar(
        base: sinDatos,
        mia: (
          const [
            Serie(id: 'a', titulo: 'X', quiero: {2}),
          ],
          const [],
          const [l],
        ),
        otra: (
          const [
            Serie(id: 'b', titulo: 'x', tengo: {2}),
          ],
          const [],
          const [],
        ),
      );
      expect(r.$1.single.id, 'b');
      expect(r.$1.single.quiero, isEmpty);
      expect(r.$3.single.series, {'b'});
    });

    test('las listas se juntan sin perder nada', () {
      Datos d(List<Lista> l) => (const [], const [], l);
      Lista l(Set<String> series) =>
          Lista(id: '1', nombre: 'Favoritos', series: series);
      final r = fusionar(
        base: d([
          l({'a'}),
        ]),
        mia: d([
          l({'a', 'b'}),
        ]),
        otra: d([l({}), const Lista(id: '2', nombre: 'Otra')]),
      ).$3;
      expect(r.map((x) => x.series), [
        {'b'},
        <String>{},
      ]);
    });
  });

  test('dejar de buscar quita la serie si solo estaba por eso', () async {
    final c = (await Mundo.nuevo()).coleccion;
    await c.poner(
      const Serie(id: '1', titulo: 'A', quiero: {3}, soloBuscada: true),
    );
    await c.poner(const Serie(id: '2', titulo: 'B', tengo: {1}, quiero: {3}));
    final antes = c.porId('1')!;
    await c.dejarDeBuscar('1', 3);
    await c.dejarDeBuscar('2', 3);
    expect(c.series.map((s) => s.id), ['2']);
    await c.reponer(antes, 3);
    expect(c.buscados.single.$1.id, '1');
  });

  test('las cuentas de la colección', () {
    final e = Estadisticas(
      [
        Serie(
          id: '1',
          titulo: 'A',
          editorial: 'Norma',
          tengo: const {1, 2, 3},
          leidos: const {1},
          total: 3,
          precio: 10,
          fichas: {
            1: FichaTomo(precio: 5, leido: DateTime(2026, 12, 2)),
            2: FichaTomo(comprado: DateTime(2026, 11, 30)),
            3: FichaTomo(comprado: DateTime(2024)),
          },
        ),
        const Serie(id: '2', titulo: 'B', tengo: {1}),
        const Serie(id: '3', titulo: 'C', quiero: {1}),
      ],
      const [],
      hoyDePrueba,
    );
    expect((e.series, e.completas, e.tomos, e.leidos), (2, 1, 4, 1));
    expect((e.gastado, e.sinPrecio), (25, 1));
    expect(e.meses, hasLength(12));
    expect((e.meses[10].comprados, e.meses[11].leidos), (1, 1));
    expect(e.editoriales.first.key, 'Norma');
  });

  testWidgets('leer el siguiente de la pila y deshacer', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.poner(
      const Serie(id: '1', titulo: 'Prueba', tengo: {1, 2}, leidos: {1}),
    );
    await t.pumpWidget(m.app);
    await t.tap(find.text('Leer'));
    await t.pumpAndSettle();
    expect(find.text('1 tomo por leer'), findsOneWidget);
    await t.tap(find.byTooltip('He leído Prueba 2'));
    await t.pumpAndSettle();
    expect(find.text('¡Al día!'), findsOneWidget);
    expect(m.coleccion.porId('1')!.fichas[2]!.leido, DateTime(2026, 12, 22));
    await t.tap(find.text('Deshacer'));
    await t.pumpAndSettle();
    expect(m.coleccion.porId('1')!.leidos, {1});
  });

  testWidgets('apuntar una novedad y comprarla', (t) async {
    final m = await Mundo.nuevo();
    m.coleccion.catalogo = Catalogo([
      FichaCatalogo(
        titulo: 'Prueba',
        editorial: 'Norma',
        lanzamientos: [
          Lanzamiento(tomo: 7, fecha: DateTime(2026, 12, 21), precio: 9.5),
        ],
      ),
    ]);
    await t.pumpWidget(m.app);
    await t.tap(find.text('Novedades'));
    await t.pumpAndSettle();
    expect(find.text('Norma, 21 de diciembre. 9,50 €'), findsOneWidget);
    await t.tap(find.byTooltip('Buscar Prueba 7'));
    await t.pumpAndSettle();
    await t.tap(find.text('Comprar'));
    await t.pumpAndSettle();
    expect(find.text('También buscas'), findsOneWidget);
    await t.tap(find.byTooltip('Ya he comprado Prueba 7'));
    await t.pumpAndSettle();
    expect(m.coleccion.series.single.tengo, {7});
    expect(m.coleccion.buscados, isEmpty);
  });

  testWidgets('la ficha de un tomo se guarda sola', (t) async {
    final m = await Mundo.nuevo();
    final c = m.coleccion;
    await c.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(m.app);
    await t.tap(find.text('Prueba'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Tomo 1,')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilterChip, 'Leído'));
    await t.enterText(find.widgetWithText(TextField, 'Precio'), '9,95');
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(ChoiceChip, '8'));
    await t.tap(find.widgetWithText(ChoiceChip, '8'));
    await t.pumpAndSettle();
    final f = c.porId('1')!.fichas[1]!;
    expect((f.precio, f.nota, f.leido), (9.95, 8, DateTime(2026, 12, 22)));
    await t.ensureVisible(find.text('Usar 9,95 € en toda la serie'));
    await t.tap(find.text('Usar 9,95 € en toda la serie'));
    await t.pumpAndSettle();
    expect(c.porId('1')!.precioDe(2), 9.95);
  });

  testWidgets('crear una lista y meter una serie', (t) async {
    final m = await Mundo.nuevo();
    await m.coleccion.poner(const Serie(id: '1', titulo: 'Prueba', tengo: {1}));
    await t.pumpWidget(m.app);
    await t.tap(find.text('Manga'));
    await t.pumpAndSettle();
    await t.tap(find.text('Listas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Crear lista'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Para prestar');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Añadir títulos'));
    await t.pumpAndSettle();
    await t.tap(find.byType(CheckboxListTile));
    await t.pumpAndSettle();
    final l = m.coleccion.listas.single;
    expect((l.nombre, l.series.single), ('Para prestar', '1'));
  });
}
