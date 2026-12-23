import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../modelo/ficha_tomo.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'pagina_tomo.dart';
import 'portada.dart';

/// Lo que has apuntado para comprar, aunque no sea el que toca.
class Buscados extends StatelessWidget {
  const Buscados({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final buscados = coleccion.buscados;
    if (buscados.isEmpty) {
      return const Vacio(
        titulo: 'No buscas nada',
        detalle:
            'Pulsa el marcador de una novedad, o «Lo busco» en la ficha de un '
            'tomo, y lo tendrás aquí a mano.',
      );
    }
    final precios = [for (final (s, n) in buscados) ?s.precioDe(n)];
    final suma = precios.fold(0.0, (a, b) => a + b);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 96),
      children: [
        Text(
          [
            '${buscados.length} ${buscados.length == 1 ? 'tomo' : 'tomos'}',
            if (precios.isNotEmpty)
              precios.length == buscados.length
                  ? escribirPrecio(suma)
                  : 'más de ${escribirPrecio(suma)}',
          ].join(', '),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        for (final (s, n) in buscados)
          FilaBuscado(coleccion: coleccion, serie: s, tomo: n),
      ],
    );
  }
}

class FilaBuscado extends StatelessWidget {
  const FilaBuscado({
    super.key,
    required this.coleccion,
    required this.serie,
    required this.tomo,
  });

  final Coleccion coleccion;
  final Serie serie;
  final int tomo;

  @override
  Widget build(BuildContext context) {
    final salida = serie.lanzamientoDe(tomo);
    final precio = serie.precioDe(tomo);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Portada(
        titulo: serie.titulo,
        cartel: coleccion.portadaDe(serie, tomo) ?? serie.cartel,
        ancho: 38,
      ),
      title: Text(
        serie.total == 1 ? serie.titulo : '${serie.titulo} $tomo',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [
          if (salida != null && !salida.haSalido(coleccion.hoy))
            'Sale el ${diaYMes(salida.fecha)}'
          else if (serie.editorial.isNotEmpty)
            serie.editorial,
          if (precio != null) escribirPrecio(precio),
        ].join(', '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Dejar de buscar ${serie.titulo} $tomo',
            icon: const Icon(Icons.bookmark_remove_outlined),
            onPressed: () {
              coleccion.dejarDeBuscar(serie.id, tomo);
              avisar(
                context,
                'Ya no buscas ${serie.titulo} $tomo',
                deshacer: () => coleccion.reponer(serie, tomo),
              );
            },
          ),
          IconButton(
            tooltip: 'Ya he comprado ${serie.titulo} $tomo',
            icon: const Icon(Icons.check_circle_outline, size: 28),
            onPressed: () {
              coleccion.marcar(serie.id, tomo, tengo: true, comprado: true);
              avisar(
                context,
                '${serie.titulo} $tomo, comprado',
                deshacer: () => coleccion.restaurarTomo(serie, tomo),
              );
            },
          ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              PaginaTomo(coleccion: coleccion, id: serie.id, tomo: tomo),
        ),
      ),
    );
  }
}
