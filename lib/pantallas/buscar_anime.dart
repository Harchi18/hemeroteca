import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/kitsu.dart';
import '../datos/tmdb.dart';
import '../modelo/anime.dart';
import '../tema.dart';
import 'busqueda.dart';
import 'editar_anime.dart';
import 'efectos.dart';
import 'portada.dart';

/// Buscar un anime y marcarlo con un toque, sin salir de la lista.
class BuscarAnime extends StatefulWidget {
  const BuscarAnime({
    super.key,
    required this.coleccion,
    required this.ajustes,
    this.fuente,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;

  /// Solo para las pruebas.
  final FuenteAnime? fuente;

  @override
  State<BuscarAnime> createState() => _BuscarAnimeState();
}

class _BuscarAnimeState extends State<BuscarAnime> {
  late final FuenteAnime _fuente =
      widget.fuente ??
      (widget.ajustes.claveTmdb.isEmpty
          ? Kitsu()
          : Tmdb(widget.ajustes.claveTmdb));

  Coleccion get _c => widget.coleccion;

  @override
  void dispose() {
    if (widget.fuente == null) _fuente.cerrar();
    super.dispose();
  }

  /// Guarda [a] con ese estado. Si ya estaba así, abre su ficha.
  Future<void> _marcar(Anime a, EstadoAnime estado) async {
    final antes = _c.animeComo(a);
    if (antes?.estado == estado) return _abrir(antes!, _vuelo(a));
    final id = antes?.id ?? '${DateTime.now().microsecondsSinceEpoch}';
    avisar(
      context,
      estado == EstadoAnime.vista
          ? '${a.titulo}, vista'
          : '${a.titulo}, en tus pendientes',
      deshacer: () =>
          antes == null ? _c.quitarAnime(id) : _c.desmarcarAnime(antes),
    );
    await _c.ponerAnime((antes ?? a).copia(id: id).conEstado(estado));
    // TMDB no dice los episodios al buscar, y hacen falta para «vista».
    if (antes == null && a.tmdbId != null) await _completar(id);
  }

  Future<void> _completar(String id) async {
    final a = _c.animePorId(id);
    if (a == null) return;
    try {
      final lleno = await _fuente.completar(a);
      final ahora = _c.animePorId(id);
      if (ahora == null || ahora.episodios != null) return;
      final nuevo = ahora.copia(
        episodios: () => lleno.episodios,
        estreno: () => lleno.estreno,
      );
      await _c.ponerAnime(
        nuevo.estado == EstadoAnime.vista
            ? nuevo.conEstado(EstadoAnime.vista)
            : nuevo,
      );
    } catch (_) {
      // Se completará solo la próxima vez que se abra la app.
    }
  }

  String _vuelo(Anime a) => 'busca-${a.tipo.name}-${a.kitsuId ?? a.tmdbId}';

  void _abrir(Anime a, String vuelo) {
    // Lo que se haga dentro ya no es lo que deshace el aviso.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditarAnime(coleccion: _c, anime: a, vuelo: vuelo),
      ),
    );
  }

  void _aMano(String texto) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => EditarAnime(coleccion: _c, tituloInicial: texto),
    ),
  );

  @override
  Widget build(BuildContext context) => PantallaBusqueda<Anime>(
    titulo: 'Añadir anime',
    pista: 'Series y pelis. Vale en español, en inglés o en japonés.',
    buscar: _fuente.buscar,
    clave: _vuelo,
    fuente: _fuente is Tmdb ? 'TMDB' : 'Kitsu',
    pagina: _fuente is Tmdb
        ? Uri.https('www.themoviedb.org')
        : Uri.https('kitsu.app'),
    boton: ('Añadir a mano', _aMano),
    fila: (context, a) =>
        ListenableBuilder(listenable: _c, builder: (context, _) => _fila(a)),
  );

  Widget _fila(Anime a) {
    final mio = _c.animeComo(a);
    final estado = mio?.estado;
    return FilaResultado(
      portada: SelloAlMarcar(
        marcado: estado == EstadoAnime.vista,
        child: Portada(
          titulo: a.titulo,
          cartel: a.cartel,
          ancho: 60,
          vuelo: _vuelo(a),
        ),
      ),
      titulo: a.titulo,
      detalle: [
        a.tipo.nombre,
        if (a.anio != null) '${a.anio}',
        if (a.episodios case final n? when n > 1) '$n episodios',
      ].join(', '),
      nota: estado?.nombre,
      alTocar: () => _abrir(mio ?? a, _vuelo(a)),
      acciones: [
        BotonMarca(
          ayuda: 'Quiero verla: ${a.titulo}',
          marcado: estado == EstadoAnime.pendiente,
          icono: Icons.bookmark_add_outlined,
          iconoMarcado: Icons.bookmark_added,
          alPulsar: () => _marcar(a, EstadoAnime.pendiente),
        ),
        BotonMarca(
          ayuda: 'Ya la he visto: ${a.titulo}',
          marcado: estado == EstadoAnime.vista,
          icono: Icons.check_circle_outline,
          iconoMarcado: Icons.check_circle,
          alPulsar: () => _marcar(a, EstadoAnime.vista),
        ),
      ],
    );
  }
}
