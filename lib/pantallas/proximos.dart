import 'package:flutter/material.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../tema.dart';
import 'detalle_serie.dart';

class Proximos extends StatelessWidget {
  const Proximos({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final salidas = coleccion.proximos;
    if (salidas.isEmpty) {
      return const Vacio(
        titulo: 'Sin fechas por ahora',
        detalle:
            'Cuando se anuncie un tomo de tus series saldrá aquí. '
            'También puedes apuntar la fecha tú desde la serie.',
      );
    }
    final t = Theme.of(context);
    final filas = <Widget>[];
    String? mes;
    for (final (serie, salida) in salidas) {
      final suMes = mesYAnio(salida.fecha);
      if (suMes != mes) {
        mes = suMes;
        filas.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              suMes,
              style: t.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
      }
      filas.add(
        ListTile(
          leading: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: papelDe(serie.titulo),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${salida.fecha.day}',
              style: const TextStyle(
                color: tinta,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          title: Text(
            '${serie.titulo} ${salida.tomo}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(cuentaAtras(salida.fecha, coleccion.hoy)),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DetalleSerie(coleccion: coleccion, id: serie.id),
            ),
          ),
        ),
      );
    }
    return ListView(children: filas);
  }
}
