import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../datos/kitsu.dart' show FuenteAnime;
import '../modelo/anime.dart';
import '../modelo/fechas.dart';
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
  late Anime _a = widget.anime ?? Anime(id: '', titulo: widget.tituloInicial);
  late final _titulo = TextEditingController(text: _a.titulo);
  late final _vistos = TextEditingController(
    text: _a.vistos == 0 ? '' : '${_a.vistos}',
  );
  late final _episodios = TextEditingController(text: _a.episodios?.toString());

  bool get _nuevo => _a.id.isEmpty;
  bool _buscandoTemporadas = false;

  @override
  void initState() {
    super.initState();
    if (_a.deInternet && _a.tipo == TipoAnime.serie) _traerTemporadas();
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
    setState(() {
      _buscandoTemporadas = false;
      final n = nuevo;
      if (n == null) return;
      if (_titulo.text == antes.titulo) _titulo.text = n.titulo;
      _a = _a.copia(
        kitsuId: n.kitsuId,
        temporadas: n.temporadas,
        episodios: () => n.episodios,
        cartel: () => n.cartel,
        anio: () => n.anio,
        estreno: () => n.estreno,
        vistos: _a.vistos + n.vistos - antes.vistos,
      );
      if (_nuevo && _a.estado == EstadoAnime.vista) {
        _a = _a.conEstado(EstadoAnime.vista);
      }
    });
  }

  void _ver(int hasta) => setState(() {
    _a = _a.copia(vistos: hasta);
    if (_a.episodios != null && hasta >= _a.episodios!) {
      _a = _a.copia(estado: EstadoAnime.vista);
    } else if (_a.estado != EstadoAnime.dejada) {
      _a = _a.copia(
        estado: hasta == 0 ? EstadoAnime.pendiente : EstadoAnime.viendo,
      );
    }
  });

  @override
  void dispose() {
    for (final c in [_titulo, _vistos, _episodios]) {
      c.dispose();
    }
    super.dispose();
  }

  void _elegirEstado(EstadoAnime e) => setState(() {
    _a = _a.temporadas.isEmpty ? _a.copia(estado: e) : _a.conEstado(e);
    if (e == EstadoAnime.vista && _episodios.text.isNotEmpty) {
      _vistos.text = _episodios.text;
    }
  });

  String? _validarVistos(String? texto) {
    final vistos = int.tryParse(texto ?? '') ?? 0;
    final total = int.tryParse(_episodios.text);
    return total != null && vistos > total ? 'Son más que el total' : null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    final serie = _a.tipo == TipoAnime.serie;
    // De internet puede haber traído algo nuevo con esta pantalla abierta.
    final ahora = widget.coleccion.animePorId(_a.id) ?? _a;
    final aMano = _a.temporadas.isEmpty;
    final vistos = aMano ? int.tryParse(_vistos.text) ?? 0 : _a.vistos;
    final total = aMano ? int.tryParse(_episodios.text) : _a.episodios;
    await widget.coleccion.ponerAnime(
      _a.copia(
        cartel: () => _a.cartel ?? ahora.cartel,
        estreno: () => _a.estreno ?? ahora.estreno,
        id: _nuevo ? '${DateTime.now().microsecondsSinceEpoch}' : null,
        titulo: _titulo.text.trim(),
        vistos: serie ? vistos : 0,
        episodios: () => serie ? total : null,
      ),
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
  Widget build(BuildContext context) {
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
        titulo: Text(_nuevo ? 'Añadir anime' : 'Editar anime'),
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
                            setState(() => _a = _a.copia(tipo: s.single)),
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
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _episodios,
                    keyboardType: TextInputType.number,
                    inputFormatters: numeros,
                    decoration: const InputDecoration(labelText: 'Total'),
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
                      setState(() => _a = _a.copia(nota: () => si ? n : null)),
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
          const SizedBox(height: 28),
          FilledButton(onPressed: _guardar, child: const Text('Guardar')),
        ],
      ),
    );
  }
}
