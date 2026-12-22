import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/catalogo.dart';

bool _isbnValido(String isbn) {
  if (!RegExp(r'^97[89]\d{10}$').hasMatch(isbn)) return false;
  var suma = 0;
  for (var i = 0; i < 13; i++) {
    suma += int.parse(isbn[i]) * (i.isEven ? 1 : 3);
  }
  return suma % 10 == 0;
}

/// Valida el catálogo real: un fallo aquí evita publicar fechas rotas.
void main() {
  test('el catálogo publicado es correcto', () {
    final c = Catalogo.desdeTexto(
      File('catalogo/catalogo.json').readAsStringSync(),
    );
    expect(c.actualizado, matches(r'^\d{4}-\d\d-\d\d$'));
    final vistas = <String>{};
    for (final f in c.fichas) {
      final clave = normalizar('${f.titulo}${f.editorial}');
      expect(vistas.add(clave), isTrue, reason: '${f.titulo} está repetida');
      final tomos = f.lanzamientos.map((l) => l.tomo);
      expect(tomos.toSet().length, tomos.length, reason: f.titulo);
      for (final isbn in f.lanzamientos.map((l) => l.isbn).nonNulls) {
        expect(_isbnValido(isbn), isTrue, reason: '${f.titulo}: $isbn');
      }
    }
  });
}
