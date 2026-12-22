import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'portada.dart';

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
        detalle:
            'Busca tus mangas y di qué tomos tienes. Aquí verás cuál te toca '
            'comprar.',
      );
    }
    final porComprar = <Serie>[];
    final enEspera = <Serie>[];
    for (final s in todas) {
      if (s.compra(hoy).hayAlgo) {
        porComprar.add(s);
      } else if (!s.completa) {
        enEspera.add(s);
      }
    }
    if (porComprar.isEmpty && enEspera.isEmpty) {
      return const Vacio(
        titulo: 'Las tienes todas completas',
        detalle: 'No falta ningún tomo en tus series.',
      );
    }
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final s in porComprar)
          Padding(
            key: ValueKey(s.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: _Fila(serie: s, coleccion: coleccion),
          ),
        if (enEspera.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
            child: Semantics(
              header: true,
              child: Text(
                'Esperando el siguiente',
                style: t.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          for (final s in enEspera)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Portada(titulo: s.titulo, cartel: s.cartel, ancho: 36),
              title: Text(
                s.titulo,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(_espera(s, hoy)),
              onTap: () => _abrir(context, s),
            ),
        ],
      ],
    );
  }

  String _espera(Serie s, DateTime hoy) {
    final l = s.compra(hoy).enEspera;
    final hasta = s.tengo.isEmpty
        ? 'Aún no tienes ninguno'
        : 'Tienes ${s.tengo.length == 1 ? '' : 'hasta '}el ${s.ultimoMio}';
    return l == null
        ? '$hasta. El ${s.ultimoMio + 1} no tiene fecha.'
        : '$hasta. El ${l.tomo} sale el ${diaYMes(l.fecha)}.';
  }

  void _abrir(BuildContext context, Serie s) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DetalleSerie(coleccion: coleccion, id: s.id),
    ),
  );
}

class _Fila extends StatefulWidget {
  const _Fila({required this.serie, required this.coleccion});

  final Serie serie;
  final Coleccion coleccion;

  @override
  State<_Fila> createState() => _FilaState();
}

class _FilaState extends State<_Fila> {
  DateTime? _ultimoToque;

  /// Al marcar un tomo, el botón pasa a ser el del siguiente. Un doble toque
  /// daría por comprado un tomo que no tienes, así que se ignora.
  void _comprado(int numero) {
    final ahora = DateTime.now();
    final antes = _ultimoToque;
    if (antes != null && ahora.difference(antes).inMilliseconds < 800) return;
    _ultimoToque = ahora;

    final c = widget.coleccion;
    final id = widget.serie.id;
    c.marcar(id, numero, tengo: true);
    avisar(
      context,
      '${widget.serie.titulo} $numero, comprado',
      deshacer: () => c.marcar(id, numero, tengo: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final serie = widget.serie;
    final compra = serie.compra(widget.coleccion.hoy);
    final numero = compra.siguiente ?? compra.huecos.first;
    final espera = compra.enEspera;
    final resto = [
      for (final h in compra.huecos)
        if (h != numero) h,
    ];
    const cuerpo = TextStyle(color: tinta, fontSize: 14);
    return Material(
      color: papelDe(serie.titulo),
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                DetalleSerie(coleccion: widget.coleccion, id: serie.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          child: Row(
            children: [
              if (serie.cartel != null) ...[
                Portada(titulo: serie.titulo, cartel: serie.cartel, ancho: 56),
                const SizedBox(width: 12),
              ] else
                const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serie.titulo,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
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
                          : 'Tienes ${serie.tengo.length == 1 ? 'el ' : ''}${escribirTomos(serie.tengo)}',
                      semanticsLabel: serie.tengo.isEmpty
                          ? null
                          : 'Tienes ${tomosHablados(serie.tengo)}',
                      style: cuerpo,
                    ),
                    if (resto.isNotEmpty)
                      Text(
                        'También te ${resto.length == 1 ? 'falta' : 'faltan'} '
                        '${enumerarTomos(resto)}',
                        style: cuerpo.copyWith(fontWeight: FontWeight.w700),
                      ),
                    if (espera != null)
                      Text(
                        'El ${espera.tomo} sale el ${diaYMes(espera.fecha)}',
                        style: cuerpo,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$numero',
                semanticsLabel: 'Compra el $numero',
                // Ya es enorme: si creciera más, no dejaría sitio al título.
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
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
                onPressed: () => _comprado(numero),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
