import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/catalogo.dart';
import 'package:hemeroteca/modelo/anime.dart';
import 'package:hemeroteca/modelo/fechas.dart';
import 'package:hemeroteca/modelo/serie.dart';
import 'package:hemeroteca/modelo/tomos.dart';

void main() {
  final hoy = DateTime(2026, 12, 22, 18);

  group('tomos', () {
    test('lee rangos y sueltos', () {
      expect(leerTomos('1-3, 5'), {1, 2, 3, 5});
      expect(leerTomos(''), isEmpty);
      expect(leerTomos('0-2'), {0, 1, 2});
    });
    test('rechaza lo que no entiende', () {
      for (final malo in ['a', '5-2', '1000', '1-', '1 2']) {
        expect(() => leerTomos(malo), throwsFormatException, reason: malo);
      }
    });
    test('enumera como se diría', () {
      expect(enumerarTomos([7]), 'el 7');
      expect(enumerarTomos([7, 9]), 'el 7 y el 9');
      expect(enumerarTomos([1, 2, 3, 7]), 'los tomos 1-3, 7');
      expect(tomosHablados({1, 2, 3}), '1 al 3');
    });
    test('escribe agrupando', () {
      expect(escribirTomos({5, 1, 3, 2}), '1-3, 5');
      expect(escribirTomos({}), '');
    });
  });

  group('qué comprar', () {
    Serie serie({
      Set<int> tengo = const {},
      int? total,
      int? publicados,
      List<Lanzamiento> salidas = const [],
    }) => Serie(
      id: 'x',
      titulo: 'X',
      tengo: tengo,
      total: total,
      publicados: publicados,
      lanzamientos: salidas,
    );

    test('huecos y siguiente', () {
      final c = serie(tengo: {1, 2, 4}).compra(hoy);
      expect(c.huecos, [3]);
      expect(c.siguiente, 5);
    });
    test('sin tomos toca el primero', () {
      expect(serie().compra(hoy).siguiente, 1);
    });
    test('una serie completa no pide nada', () {
      final s = serie(tengo: {1, 2, 3}, total: 3);
      expect(s.completa, isTrue);
      expect(s.compra(hoy).hayAlgo, isFalse);
    });
    test('no manda comprar lo que no ha salido', () {
      final c = serie(
        tengo: {1},
        salidas: [Lanzamiento(tomo: 2, fecha: DateTime(2027, 1, 15))],
      ).compra(hoy);
      expect(c.siguiente, isNull);
      expect(c.enEspera?.tomo, 2);
      expect(serie(tengo: {1}, publicados: 1).compra(hoy).hayAlgo, isFalse);
    });
    test('el mismo día de salida ya se compra', () {
      final c = serie(
        tengo: {1},
        salidas: [Lanzamiento(tomo: 2, fecha: DateTime(2026, 12, 22))],
      ).compra(hoy);
      expect(c.siguiente, 2);
    });
  });

  test('los días no se descuadran con el cambio de hora', () {
    expect(diasHasta(DateTime(2027, 4, 1), DateTime(2027, 3, 1, 23)), 31);
    expect(cuentaAtras(DateTime(2026, 12, 23), hoy), 'Mañana');
  });

  test('una serie sobrevive a guardarse y leerse', () {
    final s = Serie(
      id: '1',
      titulo: 'Á',
      editorial: 'E',
      total: 9,
      tengo: const {2, 1},
      leidos: const {1},
      isbns: const {'9780000000002': 1},
      lanzamientos: [
        Lanzamiento(tomo: 3, fecha: DateTime(2027, 2, 3), manual: true),
      ],
    );
    expect(Serie.desdeJson(s.aJson()).aJson(), s.aJson());
  });

  group('catálogo', () {
    final catalogo = Catalogo.desdeTexto(
      '''
{"version":1,"series":[{"titulo":"Serie Ñoña!","editorial":"Una","publicados":4,
"lanzamientos":[{"tomo":5,"fecha":"2027-01-15"},{"tomo":6,"fecha":"2027-03-15"}]}]}''',
    );

    test('casa sin mirar tildes ni signos', () {
      final s = catalogo.aplicar(const Serie(id: '1', titulo: 'serie nona'));
      expect(s.publicados, 4);
      expect(s.lanzamientos, hasLength(2));
    });
    test('no mezcla editoriales', () {
      final s = catalogo.aplicar(
        const Serie(id: '1', titulo: 'Serie Ñoña', editorial: 'Otra'),
      );
      expect(s.publicados, isNull);
    });
    test('respeta la fecha apuntada a mano', () {
      final mia = DateTime(2027, 1, 20);
      final s = catalogo.aplicar(
        Serie(
          id: '1',
          titulo: 'Serie Ñoña',
          lanzamientos: [Lanzamiento(tomo: 5, fecha: mia, manual: true)],
        ),
      );
      expect(s.lanzamientos, hasLength(2));
      expect(s.lanzamientoDe(5)!.fecha, mia);
    });
  });

  group('anime', () {
    const a = Anime(id: '1', titulo: 'X', vistos: 11, episodios: 12);
    test('el último episodio la da por vista', () {
      expect(a.conUnoMas(hoy).estado, EstadoAnime.vista);
    });
    test('si hay otro anunciado sigue en marcha', () {
      final b = a.copia(
        estreno: () => Estreno(fecha: DateTime(2027, 1, 3), etiqueta: 'T2 E1'),
      );
      expect(b.conUnoMas(hoy).estado, EstadoAnime.viendo);
    });
    test('nunca pasa del total', () {
      expect(a.copia(vistos: 12).conUnoMas(hoy).vistos, 12);
    });
    test('marcarla vista completa los episodios', () {
      expect(a.conEstado(EstadoAnime.vista).vistos, 12);
    });
  });

  test('una editorial con el nombre corto o largo es la misma', () {
    const f = FichaCatalogo(titulo: 'X', editorial: 'Milky Way', publicados: 3);
    Serie serie(String editorial, {int? publicados}) => Serie(
      id: '1',
      titulo: 'X',
      editorial: editorial,
      publicados: publicados,
    );
    expect(f.es(serie('Milky Way Ediciones')), isTrue);
    expect(f.es(serie('Norma')), isFalse);
    // Un error del catálogo tiene que poder corregirse.
    expect(f.aplicar(serie('Milky Way', publicados: 5)).publicados, 3);
  });
}
