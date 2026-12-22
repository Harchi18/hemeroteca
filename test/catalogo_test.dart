import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemeroteca/datos/catalogo.dart';

/// Valida el catálogo real: un fallo aquí evita publicar fechas rotas.
void main() {
  test('el catálogo publicado es correcto', () {
    final c = Catalogo.desdeTexto(
      File('catalogo/catalogo.json').readAsStringSync(),
    );
    final vistas = <String>{};
    for (final f in c.fichas) {
      final clave = normalizar('${f.titulo}${f.editorial}');
      expect(vistas.add(clave), isTrue, reason: '${f.titulo} está repetida');
      final tomos = f.lanzamientos.map((l) => l.tomo);
      expect(tomos.toSet().length, tomos.length, reason: f.titulo);
    }
  });
}
