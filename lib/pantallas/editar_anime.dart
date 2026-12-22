import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/tmdb.dart';
import '../modelo/anime.dart';
import '../modelo/fechas.dart';
import 'mis_animes.dart' show Cartel;

class EditarAnime extends StatefulWidget {
  const EditarAnime({
    super.key,
    required this.coleccion,
    this.anime,
    this.ajustes,
    this.tituloInicial = '',
  });

  final Coleccion coleccion;

  /// Uno guardado, uno recién encontrado en TMDB (sin `id`) o nada.
  final Anime? anime;
  final Ajustes? ajustes;
  final String tituloInicial;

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

  @override
  void initState() {
    super.initState();
    if (_nuevo && _a.tmdbId != null) _completar();
  }

  @override
  void dispose() {
    for (final c in [_titulo, _vistos, _episodios]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Trae episodios y estreno. Si falla no pasa nada: se rellena a mano.
  Future<void> _completar() async {
    final clave = widget.ajustes?.claveTmdb ?? '';
    if (clave.isEmpty) return;
    final tmdb = Tmdb(clave);
    try {
      final lleno = await tmdb.completar(_a);
      if (!mounted) return;
      setState(() {
        _a = _a.copia(
          episodios: () => lleno.episodios,
          anio: () => lleno.anio,
          cartel: () => lleno.cartel,
          estreno: () => lleno.estreno,
        );
        if (_episodios.text.isEmpty) {
          _episodios.text = lleno.episodios?.toString() ?? '';
        }
        if (_a.estado == EstadoAnime.vista && _vistos.text.isEmpty) {
          _vistos.text = _episodios.text;
        }
      });
    } on ErrorTmdb {
      // Se puede guardar igual con lo que ya había.
    } finally {
      tmdb.cerrar();
    }
  }

  void _elegirEstado(EstadoAnime e) => setState(() {
    _a = _a.copia(estado: e);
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
    // TMDB puede haber traído algo nuevo con esta pantalla abierta.
    final ahora = widget.coleccion.animePorId(_a.id) ?? _a;
    await widget.coleccion.ponerAnime(
      _a.copia(
        cartel: () => ahora.cartel,
        estreno: () => ahora.estreno,
        id: _nuevo ? '${DateTime.now().microsecondsSinceEpoch}' : null,
        titulo: _titulo.text.trim(),
        vistos: serie ? int.tryParse(_vistos.text) ?? 0 : 0,
        episodios: () => serie ? int.tryParse(_episodios.text) : null,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_nuevo ? 'Añadir anime' : 'Editar anime'),
        actions: [
          if (!_nuevo)
            IconButton(
              tooltip: 'Borrar anime',
              icon: const Icon(Icons.delete_outline),
              onPressed: _borrar,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formulario,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Cartel(anime: _a, ancho: 88),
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
                          decoration: const InputDecoration(
                            labelText: 'Título',
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Escribe el título'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        if (_a.tmdbId == null)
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
              if (_a.tipo == TipoAnime.serie) ...[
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
                      onSelected: (si) => setState(
                        () => _a = _a.copia(nota: () => si ? n : null),
                      ),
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
        ),
      ),
    );
  }
}
