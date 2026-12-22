import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/sincronizador.dart';
import '../datos/tmdb.dart';
import '../modelo/anime.dart';
import '../tema.dart';
import 'editar_anime.dart';
import 'mis_animes.dart' show Cartel;
import 'pantalla_ajustes.dart';

/// Busca en TMDB. Sin clave, deja añadirlo a mano o explica cómo ponerla.
class BuscarAnime extends StatefulWidget {
  const BuscarAnime({
    super.key,
    required this.coleccion,
    required this.ajustes,
    required this.sincronizador,
    this.tmdb,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;
  final Sincronizador sincronizador;

  /// Solo para las pruebas.
  final Tmdb? tmdb;

  @override
  State<BuscarAnime> createState() => _BuscarAnimeState();
}

class _BuscarAnimeState extends State<BuscarAnime> {
  final _campo = TextEditingController();
  Timer? _espera;
  int _turno = 0;
  bool _buscando = false;
  String? _error;
  List<Anime>? _resultados;

  @override
  void dispose() {
    _espera?.cancel();
    _campo.dispose();
    super.dispose();
  }

  Tmdb _tmdb() => widget.tmdb ?? Tmdb(widget.ajustes.claveTmdb);

  void _escrito(String texto) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 450), _buscar);
  }

  Future<void> _buscar() async {
    final texto = _campo.text.trim();
    // Si llega tarde la respuesta de una búsqueda anterior, se tira.
    final turno = ++_turno;
    if (texto.length < 2) {
      setState(() {
        _resultados = null;
        _buscando = false;
      });
      return;
    }
    setState(() {
      _buscando = true;
      _error = null;
    });
    final tmdb = _tmdb();
    List<Anime>? encontrados;
    String? error;
    try {
      encontrados = await tmdb.buscar(texto);
    } on ErrorTmdb catch (e) {
      error = e.mensaje;
    } finally {
      if (widget.tmdb == null) tmdb.cerrar();
    }
    if (!mounted || turno != _turno) return;
    setState(() {
      _buscando = false;
      _error = error;
      _resultados = encontrados;
    });
  }

  void _editar(Anime? anime) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => EditarAnime(
        coleccion: widget.coleccion,
        anime: anime,
        ajustes: widget.ajustes,
        tituloInicial: _campo.text.trim(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.ajustes,
    builder: (context, _) {
      final conClave = widget.tmdb != null || widget.ajustes.claveTmdb != '';
      return Scaffold(
        appBar: AppBar(title: const Text('Añadir anime')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _campo,
                autofocus: conClave,
                enabled: conClave,
                textInputAction: TextInputAction.search,
                onChanged: _escrito,
                onSubmitted: (_) => _buscar(),
                decoration: const InputDecoration(
                  labelText: 'Título',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 4,
              child: _buscando ? const LinearProgressIndicator() : null,
            ),
            Expanded(child: conClave ? _lista() : _sinClave()),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton(
              onPressed: () => _editar(null),
              child: const Text('Añadirlo a mano'),
            ),
          ),
        ),
      );
    },
  );

  Widget _sinClave() => Vacio(
    titulo: 'Busca con carteles y episodios',
    detalle:
        'Hace falta una clave gratuita de TMDB, la base de datos de cine y '
        'series. Se pone una vez.',
    accion: FilledButton(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PantallaAjustes(
            coleccion: widget.coleccion,
            ajustes: widget.ajustes,
            sincronizador: widget.sincronizador,
          ),
        ),
      ),
      child: const Text('Poner la clave'),
    ),
  );

  Widget _lista() {
    if (_error != null) {
      return Vacio(
        titulo: 'No se ha podido buscar',
        detalle: _error!,
        accion: OutlinedButton(
          onPressed: _buscar,
          child: const Text('Reintentar'),
        ),
      );
    }
    final lista = _resultados;
    if (lista == null) return const SizedBox.shrink();
    if (lista.isEmpty) {
      return const Vacio(
        titulo: 'Sin resultados',
        detalle: 'Prueba con el título en inglés o en japonés.',
      );
    }
    return ListView.builder(
      itemCount: lista.length,
      itemBuilder: (_, i) {
        final a = lista[i];
        final ya = widget.coleccion.animeConTmdb(a.tipo, a.tmdbId!);
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Cartel(anime: a, ancho: 40),
          title: Text(
            a.titulo,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            [
              a.tipo.nombre,
              if (a.anio != null) '${a.anio}',
              if (ya != null) 'Ya la tienes: ${ya.estado.nombre.toLowerCase()}',
            ].join(', '),
          ),
          onTap: () => _editar(ya ?? a),
        );
      },
    );
  }
}
