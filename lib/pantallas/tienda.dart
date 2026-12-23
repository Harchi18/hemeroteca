import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/fechas.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';
import '../tema.dart';
import 'buscados.dart';
import 'detalle_serie.dart';
import 'efectos.dart';
import 'portada.dart';

/// Lo que miras de pie delante de la estantería: el número, en grande.
class Tienda extends StatefulWidget {
  const Tienda({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  State<Tienda> createState() => _TiendaState();
}

class _TiendaState extends State<Tienda> {
  /// Mientras cae el sello, la fila sigue enseñando la serie como estaba. Lo
  /// comprado ya está guardado.
  final _sellando = <String, Serie>{};
  final _plegando = <String>{};

  Coleccion get coleccion => widget.coleccion;

  void _comprar(Serie s, int numero) {
    if (!sinMovimiento(context)) setState(() => _sellando[s.id] = s);
    coleccion.marcar(s.id, numero, tengo: true, comprado: true);
    avisar(
      context,
      '${s.titulo} $numero, comprado',
      deshacer: () {
        coleccion.restaurarTomo(s, numero);
        if (mounted) _soltar(s.id);
      },
    );
    if (sinMovimiento(context)) _celebrarSiAcaba(s);
  }

  void _celebrarSiAcaba(Serie antes) {
    final ahora = coleccion.porId(antes.id);
    if (ahora == null || antes.completa || !ahora.completa) return;
    celebrar(
      context,
      lema: '¡COMPLETA!',
      titulo: ahora.titulo,
      cartel: ahora.caratula,
    );
  }

  /// El sello ya se ha secado: el número rueda al siguiente o, si no hay más
  /// que comprar, la fila se pliega.
  void _secado(Serie antes) {
    if (!mounted || !_sellando.containsKey(antes.id)) return;
    _celebrarSiAcaba(antes);
    final ahora = coleccion.porId(antes.id);
    if (ahora != null && !ahora.compra(coleccion.hoy).hayAlgo) {
      setState(() => _plegando.add(antes.id));
    } else {
      _soltar(antes.id);
    }
  }

  void _perdida(String id) {
    if (mounted && _sellando.containsKey(id)) _soltar(id);
  }

  void _soltar(String id) => setState(() {
    _sellando.remove(id);
    _plegando.remove(id);
  });

  @override
  Widget build(BuildContext context) {
    final hoy = coleccion.hoy;
    final todas = [for (final s in coleccion.estanteria) _sellando[s.id] ?? s];
    final buscados = _buscados(hoy);
    if (todas.isEmpty && buscados.isEmpty) {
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
    if (porComprar.isEmpty && enEspera.isEmpty && buscados.isEmpty) {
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
          _Plegable(
            key: ValueKey(s.id),
            plegar: _plegando.contains(s.id),
            alAcabar: () => _soltar(s.id),
            child: _Fila(
              serie: s,
              coleccion: coleccion,
              sellando: _sellando.containsKey(s.id),
              alComprar: (n) => _comprar(s, n),
              alSecar: () => _secado(s),
              alPerder: () => _perdida(s.id),
            ),
          ),
        if (buscados.isNotEmpty) ...[
          _seccion(t, 'También buscas'),
          for (final (s, n) in buscados)
            FilaBuscado(
              key: ValueKey('busco-${s.id}-$n'),
              coleccion: coleccion,
              serie: s,
              tomo: n,
            ),
        ],
        if (enEspera.isNotEmpty) ...[
          _seccion(t, 'Esperando el siguiente'),
          for (final s in enEspera)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Portada.de(s, ancho: 36, vuelo: 'serie-${s.id}'),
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

  Widget _seccion(ThemeData t, String titulo) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
    child: Semantics(
      header: true,
      child: Text(
        titulo,
        style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    ),
  );

  /// Lo apuntado que ya se puede comprar y no está arriba.
  List<(Serie, int)> _buscados(DateTime hoy) => [
    for (final (s, n) in coleccion.buscados)
      if ((s.lanzamientoDe(n)?.haSalido(hoy) ?? true) &&
          (s.soloBuscada ||
              (s.compra(hoy).siguiente != n &&
                  !s.compra(hoy).huecos.contains(n))))
        (s, n),
  ];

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

/// Recoge su hueco poco a poco en vez de desaparecer de golpe.
class _Plegable extends StatelessWidget {
  const _Plegable({
    super.key,
    required this.plegar,
    required this.alAcabar,
    required this.child,
  });

  final bool plegar;
  final VoidCallback alAcabar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const dura = Duration(milliseconds: 300);
    return ClipRect(
      // El sello, al caer, se sale de la fila.
      clipBehavior: plegar ? Clip.hardEdge : Clip.none,
      child: AnimatedAlign(
        alignment: Alignment.topCenter,
        heightFactor: plegar ? 0 : 1,
        duration: dura,
        curve: Curves.easeInOutCubic,
        onEnd: () {
          if (plegar) alAcabar();
        },
        child: AnimatedOpacity(
          opacity: plegar ? 0 : 1,
          duration: dura,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatefulWidget {
  const _Fila({
    required this.serie,
    required this.coleccion,
    required this.sellando,
    required this.alComprar,
    required this.alSecar,
    required this.alPerder,
  });

  final Serie serie;
  final Coleccion coleccion;
  final bool sellando;
  final ValueChanged<int> alComprar;
  final VoidCallback alSecar;

  /// La fila ha salido de pantalla con el sello a medias.
  final VoidCallback alPerder;

  @override
  State<_Fila> createState() => _FilaState();
}

class _FilaState extends State<_Fila> with SingleTickerProviderStateMixin {
  late final AnimationController _golpe =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 840),
      )..addListener(() {
        // Con el sello aún puesto, para que al irse se vea ya el siguiente.
        if (_golpe.value > 0.72 && !_secado) {
          _secado = true;
          widget.alSecar();
        }
      });
  bool _secado = false;
  DateTime? _ultimoToque;

  @override
  void didUpdateWidget(_Fila antes) {
    super.didUpdateWidget(antes);
    if (widget.sellando && !antes.sellando) {
      _secado = false;
      _golpe.forward(from: 0);
    }
  }

  @override
  void dispose() {
    // Avisar ahora cambiaría la lista mientras se está desmontando.
    if (widget.sellando) scheduleMicrotask(widget.alPerder);
    _golpe.dispose();
    super.dispose();
  }

  /// Al marcar un tomo, el botón pasa a ser el del siguiente. Un doble toque
  /// daría por comprado un tomo que no tienes, así que se ignora.
  void _comprado(int numero) {
    final ahora = DateTime.now();
    final antes = _ultimoToque;
    if (widget.sellando) return;
    if (antes != null && ahora.difference(antes).inMilliseconds < 800) return;
    _ultimoToque = ahora;
    HapticFeedback.mediumImpact();
    widget.alComprar(numero);
  }

  @override
  Widget build(BuildContext context) {
    final serie = widget.serie;
    final compra = serie.compra(widget.coleccion.hoy);
    final numero = compra.siguiente ?? compra.huecos.first;
    final espera = compra.enEspera;
    // La del que toca: es la que hay que encontrar en la tienda.
    final portada = serie.portadaDe(numero) ?? serie.caratula;
    final resto = [
      for (final h in compra.huecos)
        if (h != numero) h,
    ];
    const cuerpo = TextStyle(color: tinta, fontSize: 14);
    final tarjeta = Material(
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
              if (portada != null) ...[
                Portada.tomo(
                  serie,
                  numero,
                  ancho: 56,
                  vuelo: 'serie-${serie.id}',
                ),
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
                    if (compra.siguiente != null && !compra.seguro)
                      Text('No sé si el $numero ha salido ya', style: cuerpo),
                    if (espera != null)
                      Text(
                        'El ${espera.tomo} sale el ${diaYMes(espera.fecha)}',
                        style: cuerpo,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                label: 'Compra el $numero',
                excludeSemantics: true,
                // Ya es enorme: si creciera más, no dejaría sitio al título.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: NumeroRodante(
                    numero,
                    estilo: const TextStyle(
                      color: tinta,
                      fontFamily: letraRotulo,
                      fontSize: 38,
                      letterSpacing: -1,
                      height: 1.15,
                    ),
                  ),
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
    return Stack(
      children: [
        tarjeta,
        Positioned(
          right: 22,
          top: 0,
          bottom: 0,
          child: Center(child: Sello(golpe: _golpe, tamano: 78)),
        ),
      ],
    );
  }
}
