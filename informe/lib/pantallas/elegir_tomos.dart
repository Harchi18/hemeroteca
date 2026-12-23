import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/manga_updates.dart';
import '../modelo/tomos.dart';
import '../tema.dart';
import 'portada.dart';
import 'tomo.dart';
import 'tomo_portada.dart';

/// Lo que se ha dicho de una serie nueva.
typedef TomosElegidos = ({Set<int> tengo, int? total});

/// Al añadir una serie: tocas el último tomo que tienes y se marcan todos los
/// de antes. Si te falta alguno, lo quitas tocándolo.
class ElegirTomos extends StatefulWidget {
  const ElegirTomos({
    super.key,
    required this.manga,
    this.total,
    this.enEspana,
  });

  final MangaEncontrado manga;

  /// Los tomos de la edición japonesa si ya ha terminado. Llega después.
  final Future<int?>? total;

  /// Las portadas españolas que se encuentren, si [manga] no las trae.
  final Future<MangaEncontrado?>? enEspana;

  @override
  State<ElegirTomos> createState() => _ElegirTomosState();
}

class _ElegirTomosState extends State<ElegirTomos> {
  /// Los que se enseñan si nadie sabe cuántos hay.
  static const _aCiegas = 12;
  static const _tanda = 6;

  final _tengo = <int>{};

  /// Los que han salido en España, si se sabe.
  int? get _publicados => widget.manga.publicados;
  late Map<int, String> _portadas = widget.manga.portadas;

  /// Los que se han pedido de más.
  int _extra = 0;

  /// Los de la edición japonesa, y si la tuya termina en el mismo.
  int? _total;
  bool _termina = false;

  @override
  void initState() {
    super.initState();
    widget.total?.then((n) {
      if (!mounted || n == null || n > maximoTomo) return;
      setState(() {
        _total = n;
        // Si ya ha marcado más allá, o aquí hay más, su edición es otra.
        // Que haya acabado en Japón no quiere decir que aquí esté entera.
        _termina = n == 1 || n == _publicados;
        _siEsUnico();
      });
    }, onError: (_) {});
    widget.enEspana?.then((m) {
      if (mounted && m != null) setState(() => _portadas = m.portadas);
    }, onError: (_) {});
  }

  int get _maximo => _tengo.fold(0, max);

  int get _visibles => [
    // Aquí nunca hay más que en Japón.
    (_publicados ?? (_termina ? _total! : min(_aCiegas, _total ?? _aCiegas))) +
        _extra,
    _maximo,
    if (_publicados == null && !_termina) ..._portadas.keys,
  ].reduce(max);

  int get _primero => _portadas.containsKey(0) ? 0 : 1;

  /// El primer toque rellena muchos: uno detrás de otro.
  bool _cascada = false;

  void _tocar(int n) => setState(() {
    _tocado = true;
    _cascada = _tengo.isEmpty;
    if (_tengo.isEmpty) {
      _tengo.addAll([for (var i = _primero; i <= n; i++) i]);
    } else if (!_tengo.remove(n)) {
      _tengo.add(n);
    }
  });

  /// Si es un tomo único, no hay nada que elegir.
  bool _tocado = false;

  void _siEsUnico() {
    if (!_tocado && _termina && _total == 1 && _visibles == 1) _tengo.add(1);
  }

  String get _boton => switch (_tengo.length) {
    0 => 'Añadir sin tomos',
    1 => 'Añadir con 1 tomo',
    final n => 'Añadir con $n tomos',
  };

  Duration _retraso(int n) => _cascada
      ? Duration(milliseconds: min((n - 1) * 24, 480).clamp(0, 480))
      : Duration.zero;

  Widget _conPortadas(MangaEncontrado m) => RejillaTomos(
    cuantos: _visibles - _primero + 1,
    tomo: (i, ancho) {
      final n = i + _primero;
      return TomoPortada(
        key: ValueKey(n),
        numero: n,
        titulo: m.titulo,
        portada: _portadas[n],
        tengo: _tengo.contains(n),
        leido: false,
        busco: false,
        ancho: ancho,
        sello: false,
        retraso: _retraso(n),
        alTocar: () {
          HapticFeedback.selectionClick();
          _tocar(n);
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = widget.manga;
    final gris = t.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Tus tomos')),
      body: CustomScrollView(
        slivers: [
          for (final trozo in [
            SliverList.list(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Portada(
                      titulo: m.titulo,
                      cartel: _portadas[1] ?? m.cartel,
                      previa: m.miniatura,
                      respaldo: m.cartel,
                      ancho: 112,
                      vuelo: m.vuelo,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              m.titulo,
                              style: const TextStyle(
                                fontFamily: letraRotulo,
                                fontSize: 21,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (m.editorial.isNotEmpty) m.editorial,
                              if (m.anio != null) '${m.anio}',
                            ].join(', '),
                            style: t.textTheme.bodyLarge?.copyWith(color: gris),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Si aquí ya han salido todos, no hay nada que preguntar.
                if (_total case final n? when n != _publicados)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        n == 1
                            ? 'Es un tomo único'
                            : 'En España también son $n',
                      ),
                      subtitle: const Text(
                        'En Japón ya ha acabado. Actívalo si tu edición tiene los mismos.',
                      ),
                      value: _termina,
                      onChanged: _tengo.any((x) => x > n)
                          ? null
                          : (si) => setState(() => _termina = si),
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  _tengo.isEmpty
                      ? 'Toca el último tomo que tienes'
                      : _visibles == 1
                      ? 'Tócalo si no lo tienes'
                      : 'Si te falta alguno, tócalo',
                  style: t.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (!(_termina && _publicados == null))
                  Text(switch (_publicados) {
                    null => 'No sé cuántos han salido en España.',
                    0 => 'Todavía no ha salido en España.',
                    1 => 'En España ha salido 1 tomo.',
                    final n => 'En España han salido $n tomos.',
                  }, style: t.textTheme.bodyMedium?.copyWith(color: gris)),
                const SizedBox(height: 12),
              ],
            ),
            if (_portadas.isEmpty)
              SliverToBoxAdapter(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var n = 1; n <= _visibles; n++)
                      Tomo(
                        numero: n,
                        titulo: m.titulo,
                        tengo: _tengo.contains(n),
                        retraso: _retraso(n),
                        alTocar: () => _tocar(n),
                      ),
                  ],
                ),
              )
            else
              _conPortadas(m),
            SliverList.list(
              children: [
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if (_visibles < (_termina ? _total! : maximoTomo))
                      TextButton(
                        onPressed: () => setState(() => _extra += _tanda),
                        child: const Text('Ver más tomos'),
                      ),
                    if (_tengo.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() {
                          _tocado = true;
                          _tengo.clear();
                        }),
                        child: const Text('Empezar de cero'),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ])
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: trozo,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () => Navigator.pop<TomosElegidos>(context, (
              tengo: _tengo,
              total: _termina ? _total : null,
            )),
            child: Text(_boton),
          ),
        ),
      ),
    );
  }
}
