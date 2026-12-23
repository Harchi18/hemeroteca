import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../datos/kitsu.dart' show FuenteAnime;
import '../modelo/anime.dart';
import '../modelo/fechas.dart';
import '../tema.dart';
import 'efectos.dart';
import 'portada.dart';
import 'temporadas.dart';

class EditarAnime extends StatefulWidget {
  const EditarAnime({
    super.key,
    required this.coleccion,
    this.anime,
    this.tituloInicial = '',
    this.vuelo,
    this.fuente,
  });

  final Coleccion coleccion;

  /// A quién preguntar por sus temporadas.
  final FuenteAnime? fuente;

  /// Uno guardado, uno recién encontrado (sin `id`) o nada.
  final Anime? anime;
  final String tituloInicial;
  final String? vuelo;

  @override
  State<EditarAnime> createState() => _EditarAnimeState();
}

class _EditarAnimeState extends State<EditarAnime> {
  final _formulario = GlobalKey<FormState>();

  /// Mientras no esté guardado, vive aquí. Después manda la colección: cada
  /// toque se guarda al momento, partiendo de como esté.
  late Anime _borrador =
      widget.anime ?? Anime(id: '', titulo: widget.tituloInicial);
  late String? _id = _borrador.id.isEmpty ? null : _borrador.id;

  late final _titulo = TextEditingController(text: _borrador.titulo);
  late final _vistos = TextEditingController(
    text: _borrador.vistos == 0 ? '' : '${_borrador.vistos}',
  );
  late final _episodios = TextEditingController(
    text: _borrador.episodios?.toString(),
  );
  bool _buscandoTemporadas = false;

  Coleccion get _c => widget.coleccion;
  bool get _nuevo => _id == null;

  Anime get _a {
    final id = _id;
    if (id == null) return _borrador;
    // Si era una temporada suelta, puede haberse juntado con su anime.
    final a = _c.animePorId(id) ?? _c.animeComo(_borrador);
    if (a == null) return _borrador;
    _id = a.id;
    return _borrador = a;
  }

  @override
  void initState() {
    super.initState();
    if (_a.deInternet && _a.tipo == TipoAnime.serie) _traerTemporadas();
  }

  @override
  void dispose() {
    for (final c in [_titulo, _vistos, _episodios]) {
      c.dispose();
    }
    super.dispose();
  }

  void _cambiar(Anime Function(Anime) cambio) {
    final id = _id;
    if (id == null) {
      setState(() => _borrador = cambio(_borrador));
    } else {
      _c.cambiarAnime(id, cambio);
    }
  }

  /// Al buscar solo salen las temporadas más conocidas: aquí, todas.
  Future<void> _traerTemporadas() async {
    final fuente = widget.fuente;
    if (fuente == null) return;
    _buscandoTemporadas = _a.temporadas.isEmpty;
    final antes = _a;
    Anime? nuevo;
    try {
      nuevo = await fuente.completar(antes);
    } catch (_) {
      // Se quedan las que había; ya se completará solo otro día.
    }
    if (!mounted) return;
    setState(() => _buscandoTemporadas = false);
    final n = nuevo;
    if (n == null) return;
    if (_titulo.text == antes.titulo) _titulo.text = n.titulo;
    if (!_nuevo) {
      try {
        await _c.completarAnime(antes, n, fuente: fuente);
      } catch (_) {
        // Sin red a medias: se queda como estaba hasta otro día.
      }
      return;
    }
    setState(() {
      _borrador = _borrador.copia(
        kitsuId: n.kitsuId,
        temporadas: n.temporadas,
        episodios: () => n.episodios,
        cartel: () => n.cartel,
        anio: () => n.anio,
        estreno: () => n.estreno,
      );
      if (_borrador.estado == EstadoAnime.vista) {
        _borrador = _borrador.conEstado(EstadoAnime.vista);
      }
    });
  }

  void _ver(int hasta) {
    final antes = _a;
    _cambiar((a) {
      final b = a.copia(vistos: hasta);
      if (b.episodios != null && hasta >= b.episodios!) {
        return b.copia(estado: EstadoAnime.vista);
      }
      if (b.estado == EstadoAnime.dejada) return b;
      return b.copia(
        estado: hasta == 0 ? EstadoAnime.pendiente : EstadoAnime.viendo,
      );
    });
    // Quitar una temporada quita también las de después.
    if (hasta < antes.vistos - 1) {
      avisar(
        context,
        hasta == 0
            ? 'Sin empezar'
            : 'Visto hasta ${antes.temporadas.length < 2 ? 'el ' : ''}'
                  '${antes.episodio(hasta)}',
        deshacer: () {
          if (mounted) {
            _cambiar(
              (a) => a.copia(vistos: antes.vistos, estado: antes.estado),
            );
          } else {
            _c.desmarcarAnime(antes);
          }
        },
      );
    }
  }

  void _elegirEstado(EstadoAnime e) {
    if (e == EstadoAnime.vista && _episodios.text.isNotEmpty) {
      _vistos.text = _episodios.text;
    }
    _cambiar((a) => a.conEstado(e));
  }

  String? _validarVistos(String? texto) {
    final vistos = int.tryParse(texto ?? '') ?? 0;
    final total = int.tryParse(_episodios.text);
    return total != null && vistos > total ? 'Son más que el total' : null;
  }

  /// Lo que se escribe. Si no vale, se espera a que se corrija.
  void _escrito() {
    if (!_formulario.currentState!.validate()) return;
    _cambiar((a) {
      final aMano = a.tipo == TipoAnime.serie && a.temporadas.isEmpty;
      return a.copia(
        titulo: _titulo.text.trim(),
        vistos: aMano ? int.tryParse(_vistos.text) ?? 0 : null,
        episodios: aMano ? () => int.tryParse(_episodios.text) : null,
      );
    });
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    _escrito();
    await _c.ponerAnime(
      _borrador.copia(id: '${DateTime.now().microsecondsSinceEpoch}'),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _borrar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Borrar ${_a.titulo}?'),
        content: const Text('Se pierden tu nota y los episodios marcados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (si != true || !mounted) return;
    Navigator.pop(context);
    await widget.coleccion.quitarAnime(_a.id);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _c, builder: _pintar);

  Widget _pintar(BuildContext context, Widget? _) {
    final t = Theme.of(context);
    final rotulo = t.textTheme.titleSmall;
    final estreno = _a.estreno;
    final numeros = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(4),
    ];
    return Form(
      key: _formulario,
      child: PaginaConFondo(
        cartel: _a.cartel,
        titulo: Text(_nuevo ? 'Añadir anime' : 'Ficha de anime'),
        acciones: [
          if (!_nuevo)
            IconButton(
              tooltip: 'Borrar anime',
              icon: const Icon(Icons.delete_outline),
              onPressed: _borrar,
            ),
        ],
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Portada(
                titulo: _a.titulo,
                cartel: _a.cartel,
                ancho: 112,
                vuelo: widget.vuelo,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titulo,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Título'),
                      onChanged: (_) => _escrito(),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Escribe el título'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    if (!_a.deInternet)
                      SegmentedButton<TipoAnime>(
                        segments: [
                          for (final x in TipoAnime.values)
                            ButtonSegment(value: x, label: Text(x.nombre)),
                        ],
                        selected: {_a.tipo},
                        onSelectionChanged: (s) =>
                            _cambiar((a) => a.copia(tipo: s.single)),
                      )
                    else
                      Text(
                        [
                          _a.tipo.nombre,
                          if (_a.anio != null) '${_a.anio}',
                        ].join(', '),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Estado', style: rotulo),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final e in EstadoAnime.values)
                ChoiceChip(
                  label: Text(e.nombre),
                  selected: _a.estado == e,
                  onSelected: (_) => _elegirEstado(e),
                ),
            ],
          ),
          if (_buscandoTemporadas) ...[
            const SizedBox(height: 24),
            const LinearProgressIndicator(),
          ] else if (_a.temporadas.isNotEmpty) ...[
            const SizedBox(height: 24),
            Temporadas(anime: _a, alVer: _ver),
          ] else if (_a.tipo == TipoAnime.serie) ...[
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _vistos,
                    keyboardType: TextInputType.number,
                    inputFormatters: numeros,
                    decoration: const InputDecoration(
                      labelText: 'Episodios vistos',
                    ),
                    validator: _validarVistos,
                    onChanged: (_) => _escrito(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _episodios,
                    keyboardType: TextInputType.number,
                    inputFormatters: numeros,
                    decoration: const InputDecoration(labelText: 'Total'),
                    onChanged: (_) => _escrito(),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          Text(
            _a.nota == null ? 'Tu nota: sin poner' : 'Tu nota: ${_a.nota}',
            style: rotulo,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var n = 1; n <= 10; n++)
                ChoiceChip(
                  label: Text('$n'),
                  showCheckmark: false,
                  selected: _a.nota == n,
                  onSelected: (si) =>
                      _cambiar((a) => a.copia(nota: () => si ? n : null)),
                ),
            ],
          ),
          if (estreno != null &&
              diasHasta(estreno.fecha, widget.coleccion.hoy) >= 0) ...[
            const SizedBox(height: 24),
            Text(
              '${estreno.etiqueta}: ${diaYMes(estreno.fecha)}. '
              '${cuentaAtras(estreno.fecha, widget.coleccion.hoy)}.',
              style: t.textTheme.bodyLarge,
            ),
          ],
          if (_nuevo) ...[
            const SizedBox(height: 28),
            FilledButton(onPressed: _guardar, child: const Text('Guardar')),
          ],
        ],
      ),
    );
  }
}
