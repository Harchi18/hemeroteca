import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/catalogo.dart';
import 'package:hemeroteca/datos/nube.dart';
import 'package:hemeroteca/datos/sincronizador.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/fusion.dart';
import 'package:hemeroteca/modelo/serie.dart';

import 'apoyo.dart';

Serie s(String id, Set<int> tengo, {String? titulo, int? total}) =>
    Serie(id: id, titulo: titulo ?? 'Serie $id', tengo: tengo, total: total);

Datos d(List<Serie> series, [List<Anime> animes = const []]) =>
    (series, animes, const []);

Future<(Mundo, Sincronizador)> movil(NubeFalsa nube) async {
  final m = await Mundo.nuevo();
  m.sincronizador.conectar(nube);
  addTearDown(m.sincronizador.dispose);
  await m.sincronizador.sincronizar();
  return (m, m.sincronizador);
}

void main() {
  group('fusionar', () {
    List<Serie> f(List<Serie> base, List<Serie> mia, List<Serie> otra) =>
        fusionar(base: d(base), mia: d(mia), otra: d(otra)).$1;

    test('cada móvil marca un tomo distinto: valen los dos', () {
      final r = f(
        [
          s('1', {1, 2}),
        ],
        [
          s('1', {1, 2, 3}),
        ],
        [
          s('1', {1, 2, 4}),
        ],
      );
      expect(r.single.tengo, {1, 2, 3, 4});
    });
    test('quitar un tomo en uno y añadir otro en el otro', () {
      final r = f(
        [
          s('1', {1, 2}),
        ],
        [
          s('1', {1}),
        ],
        [
          s('1', {1, 2, 3}),
        ],
      );
      expect(r.single.tengo, {1, 3});
    });
    test('si solo cambia un lado, manda ese lado', () {
      final base = [
        s('1', {1}),
      ];
      expect(
        f(base, base, [
          s('1', {1}, total: 5),
        ]).single.total,
        5,
      );
      expect(
        f(base, [
          s('1', {1}, total: 5),
        ], base).single.total,
        5,
      );
    });
    test('borrar funciona en los dos sentidos', () {
      final base = [
        s('1', {1}),
        s('2', {1}),
      ];
      expect(
        f(base, [
          s('2', {1}),
        ], base).single.id,
        '2',
      );
      expect(
        f(base, base, [
          s('2', {1}),
        ]).single.id,
        '2',
      );
    });
    test('si uno borra lo que el otro acaba de cambiar, se conserva', () {
      final base = [
        s('1', {1}),
      ];
      final cambiada = [
        s('1', {1, 2}),
      ];
      expect(f(base, [], cambiada).single.tengo, {1, 2});
      expect(f(base, cambiada, []).single.tengo, {1, 2});
    });
    test('la misma serie añadida en los dos no sale repetida', () {
      final r = f(
        [],
        [
          s('a', {1}, titulo: 'Título'),
        ],
        [
          s('b', {2}, titulo: 'titulo'),
        ],
      );
      expect(r.single.tengo, {1, 2});
      expect(r.single.id, 'b');
    });
    test('en anime gana el que va más adelantado', () {
      Anime a(int vistos, [int? nota]) =>
          Anime(id: '1', titulo: 'X', vistos: vistos, nota: nota);
      final r = fusionar(
        base: d([], [a(3)]),
        mia: d([], [a(7)]),
        otra: d([], [a(5, 9)]),
      ).$2.single;
      expect((r.vistos, r.nota), (7, 9));
    });
  });

  group('fusionar, casos que rompió el crítico', () {
    Lanzamiento l(int tomo) =>
        Lanzamiento(tomo: tomo, fecha: DateTime(2027, 1, tomo), manual: true);
    Serie con(List<Lanzamiento> salidas, {int? publicados}) => Serie(
      id: '1',
      titulo: 'X',
      publicados: publicados,
      lanzamientos: salidas,
    );
    List<Serie> f(List<Serie> base, List<Serie> mia, List<Serie> otra) =>
        fusionar(base: d(base), mia: d(mia), otra: d(otra)).$1;

    test('cada móvil apunta la fecha de un tomo: valen las dos', () {
      final r = f(
        [con([])],
        [
          con([l(7)]),
        ],
        [
          con([l(8)]),
        ],
      );
      expect(r.single.lanzamientos.map((x) => x.tomo), [7, 8]);
    });
    test('que el catálogo toque una serie borrada no la resucita', () {
      final base = [con([], publicados: 1)];
      final puesta = [con([], publicados: 2)];
      expect(f(base, puesta, []), isEmpty);
      expect(f(base, [], puesta), isEmpty);
    });
    test('la editorial corta y la larga son la misma serie', () {
      const a = Serie(id: 'a', titulo: 'X', editorial: 'Milky Way');
      const b = Serie(id: 'b', titulo: 'X', editorial: 'Milky Way Ediciones');
      expect(f([], [a], [b]), hasLength(1));
    });
  });

  group('sincronizar', () {
    test('un móvil nuevo recibe lo que hay y no lo vacía', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1, 2}));
      await sa.sincronizar();
      final (b, _) = await movil(nube);
      expect(b.coleccion.series.single.tengo, {1, 2});
      expect(nube.copia, contains('Serie 1'));
    });

    test('dos móviles sin verse acaban iguales', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      final (b, sb) = await movil(nube);
      await a.coleccion.marcar('1', 2, tengo: true);
      await b.coleccion.marcar('1', 3, tengo: true);
      await sb.sincronizar();
      await sa.sincronizar();
      await sb.sincronizar();
      expect(a.coleccion.porId('1')!.tengo, {1, 2, 3});
      expect(b.coleccion.exportar(), a.coleccion.exportar());
    });

    test('si otro guarda justo a la vez, se vuelve a mezclar', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      await a.coleccion.marcar('1', 2, tengo: true);
      nube.antesDeGuardar = () {
        nube.copia = nube.copia!.replaceFirst('"tengo":[1]', '"tengo":[1,9]');
        nube.revision++;
      };
      await sa.sincronizar();
      expect(sa.error, isNull);
      expect(a.coleccion.porId('1')!.tengo, {1, 2, 9});
      expect(nube.copia, contains('"tengo":[1,2,9]'));
    });

    test('si falla la subida, lo que el otro borre no vuelve', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      final (b, sb) = await movil(nube);
      await b.coleccion.marcar('1', 2, tengo: true);
      await b.coleccion.poner(s('9', {1}));
      await sb.sincronizar();
      await a.coleccion.marcar('1', 3, tengo: true);
      nube.antesDeGuardar = () => throw const ErrorNube('corte');
      await sa.sincronizar();
      expect(sa.error, 'corte');
      await b.coleccion.marcar('1', 2, tengo: false);
      await b.coleccion.quitar('9');
      await sb.sincronizar();
      await sa.sincronizar();
      expect(a.coleccion.series.single.tengo, {1, 3});
      expect(nube.copia, isNot(contains('Serie 9')));
    });

    test('salir y volver a entrar no resucita lo borrado', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await a.coleccion.poner(s('2', {1}));
      await sa.sincronizar();
      final (b, sb) = await movil(nube);
      await sa.salir();
      nube.correo = 'yo@example.com';
      await b.coleccion.quitar('2');
      await sb.sincronizar();
      await sa.sincronizar();
      expect(a.coleccion.series.single.id, '1');
    });

    test('otra cuenta en el mismo móvil no se mezcla sin permiso', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      await sa.salir();
      final otra = NubeFalsa(correo: 'otra@example.com');
      final vuelta = Sincronizador(a.coleccion, a.prefs)..conectar(otra);
      addTearDown(vuelta.dispose);
      await vuelta.sincronizar();
      expect(vuelta.cuentaDistinta, isTrue);
      expect(otra.copia, isNull);
      await vuelta.juntarConEstaCuenta();
      expect(otra.copia, contains('Serie 1'));
    });

    test('las fechas del catálogo no viajan, pero siguen en el móvil', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.usarCatalogo(
        Catalogo.desdeTexto(
          '{"version":1,"actualizado":"2026-12-22","series":[{"titulo":"X",'
          '"editorial":"","lanzamientos":[{"tomo":2,"fecha":"2027-01-15"}]}]}',
        ),
      );
      await a.coleccion.poner(s('1', {1}, titulo: 'X'));
      await sa.sincronizar();
      expect(nube.copia, isNot(contains('2027-01-15')));
      expect(a.coleccion.proximas, hasLength(1));
      final (b, _) = await movil(nube);
      await b.coleccion.usarCatalogo(a.coleccion.catalogo);
      expect(b.coleccion.proximas, hasLength(1));
    });

    test('sin cambios no escribe', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      final antes = nube.escrituras;
      await sa.sincronizar();
      expect(nube.escrituras, antes);
    });

    test('sin red avisa, no pierde nada y luego se pone al día', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      nube.sinRed = true;
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      expect(sa.error, isNotNull);
      expect(a.coleccion.series, hasLength(1));
      nube.sinRed = false;
      await sa.sincronizar();
      expect(sa.error, isNull);
      expect(nube.copia, contains('Serie 1'));
    });

    test('no toca una copia de una versión más nueva', () async {
      final nube = NubeFalsa()
        ..copia = '{"version":99,"series":[]}'
        ..revision = 4;
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      expect(sa.error, contains('más nueva'));
      expect(nube.revision, 4);
    });

    test('un móvil con los datos dañados no vacía la nube', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1, 2}));
      await sa.sincronizar();
      final roto = await Mundo.nuevo(
        guardado: {
          'coleccion': 'roto',
          'nube_base': a.coleccion.exportar(),
          'nube_usuario': 'yo@example.com',
        },
      );
      roto.sincronizador.conectar(nube);
      addTearDown(roto.sincronizador.dispose);
      await roto.sincronizador.sincronizar();
      expect(roto.coleccion.series.single.tengo, {1, 2});
      expect(nube.copia, contains('Serie 1'));
    });

    test('borrar la cuenta deja lo del móvil', () async {
      final nube = NubeFalsa();
      final (a, sa) = await movil(nube);
      await a.coleccion.poner(s('1', {1}));
      await sa.sincronizar();
      await sa.borrarCuenta();
      expect(nube.copia, isNull);
      expect(sa.correo, isNull);
      expect(a.coleccion.series, hasLength(1));
    });
  });
}
