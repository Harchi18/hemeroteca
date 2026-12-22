import 'package:flutter/material.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';
import '../tema.dart';
import 'detalle_serie.dart';

/// Lo que miras de pie delante de la estantería: el número, en grande.
class Tienda extends StatelessWidget {
  const Tienda({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final hoy = coleccion.hoy;
    final todas = coleccion.series;
    if (todas.isEmpty) {
      return const Vacio(
        titulo: 'Aún no hay series',
        detalle: 'Añade una y di qué tomos tienes. Aquí verás cuál te toca comprar.',
      );
    }
    final pendientes = [
      for (final s in todas)
        if (s.compra(hoy).hayAlgo) s,
    ];
    if (pendientes.isEmpty) {
      return const Vacio(
        titulo: 'Estás al día',
        detalle: 'No te falta ningún tomo de los que han salido.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: pendientes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _Fila(serie: pendientes[i], coleccion: coleccion),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.serie, required this.coleccion});

  final Serie serie;
  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final compra = serie.compra(coleccion.hoy);
    final numero = compra.siguiente ?? compra.huecos.first;
    final espera = compra.enEspera;
    final resto = [
      for (final h in compra.huecos)
        if (h != numero) h,
    ];
    return Material(
      color: papelDe(serie.titulo),
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DetalleSerie(coleccion: coleccion, id: serie.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serie.titulo,
                      style: const TextStyle(
                        color: tinta,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      serie.tengo.isEmpty
                          ? 'No tienes ninguno'
                          : 'Tienes ${escribirTomos(serie.tengo)}',
                      style: const TextStyle(color: tinta, fontSize: 14),
                    ),
                    if (resto.isNotEmpty)
                      Text(
                        'También te falta ${escribirTomos(resto)}',
                        style: const TextStyle(
                          color: tinta,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (espera != null)
                      Text(
                        'El ${espera.tomo} sale el ${diaYMes(espera.fecha)}',
                        style: const TextStyle(color: tinta, fontSize: 14),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$numero',
                semanticsLabel: 'Compra el $numero',
                style: const TextStyle(
                  color: tinta,
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -2,
                  height: 1,
                ),
              ),
              IconButton(
                tooltip: 'Ya he comprado el $numero',
                color: tinta,
                icon: const Icon(Icons.check_circle_outline, size: 28),
                onPressed: () {
                  coleccion.cambiarTengo(serie.id, numero);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text('${serie.titulo} $numero, comprado'),
                        action: SnackBarAction(
                          label: 'Deshacer',
                          onPressed: () =>
                              coleccion.cambiarTengo(serie.id, numero),
                        ),
                      ),
                    );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
