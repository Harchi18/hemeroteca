import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/kitsu.dart';
import '../datos/tmdb.dart';
import '../modelo/anime.dart';
import '../modelo/parecido.dart';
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
    _cerrar();
    super.dispose();
  }

  /// Se puede salir con una ficha a medio completar: se cierra al acabar.
  int _pendientes = 0;

  void _cerrar() {
    if (widget.fuente == null && _pendientes == 0) _fuente.cerrar();
  }

  /// Guarda [a] con ese estado. Si ya estaba así, abre su ficha.
  Future<void> _marcar(Anime a, EstadoAnime estado) async {
    final antes = _c.animeComo(a);
    if (antes?.estado == estado) return _abrir(antes!, _vuelo(a));
    final id = antes?.id ?? '${DateTime.now().microsecondsSinceEpoch}';
    // Temporadas que estaban sueltas y se junten con esta.
    final recogidas = <Anime>[];
    avisar(
      context,
      estado == EstadoAnime.vista
          ? '${a.titulo}, vista'
          : '${a.titulo}, en tus pendientes',
      deshacer: () async {
        if (antes != null) return _c.desmarcarAnime(antes);
        await _c.quitarAnime(id);
        for (final x in recogidas) {
          await _c.ponerAnime(x);
        }
      },
    );
    await _c.ponerAnime((antes ?? a).copia(id: id).conEstado(estado));
    // Al buscar no salen todas las temporadas, y hacen falta para «vista».
    if (a.tipo == TipoAnime.serie && (antes?.temporadas.isEmpty ?? true)) {
      recogidas.addAll(await _completar(id));
    }
  }

  Future<List<Anime>> _completar(String id) async {
    final a = _c.animePorId(id);
    if (a == null) return const [];
    _pendientes++;
    try {
      final recogidas = await _c.completarAnime(
        a,
        await _fuente.completar(a),
        fuente: _fuente,
      );
      // «Ya la he visto» es entera, con las temporadas que no salían.
      final ahora = _c.animePorId(id);
      if (ahora != null && ahora.nuevos > 0 && ahora.vistos == a.vistos) {
        await _c.ponerAnime(ahora.conEstado(EstadoAnime.vista));
      }
      return recogidas;
    } catch (_) {
      return const []; // Se completará solo cuando se abra la app.
    } finally {
      _pendientes--;
      if (!mounted) _cerrar();
    }
  }

  String _vuelo(Anime a) => 'busca-${a.tipo.name}-${a.kitsuId ?? a.tmdbId}';

  void _abrir(Anime a, String vuelo) {
    // Lo que se haga dentro ya no es lo que deshace el aviso.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            EditarAnime(coleccion: _c, anime: a, vuelo: vuelo, fuente: _fuente),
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
    buscar: (texto) {
      _texto = texto;
      return _fuente.buscar(texto);
    },
    clave: _vuelo,
    fuente: _fuente is Tmdb ? 'TMDB' : 'Kitsu',
    pagina: _fuente is Tmdb
        ? Uri.https('www.themoviedb.org')
        : Uri.https('kitsu.app'),
    boton: ('Añadir a mano', _aMano),
    fila: (context, a) =>
        ListenableBuilder(listenable: _c, builder: (context, _) => _fila(a)),
  );

  String _texto = '';

  /// La temporada que se ha buscado por su nombre, si el anime se llama de otra
  /// forma.
  String? _incluye(Anime a) => parecido(_texto, a.titulo) < 3
      ? null
      : a.temporadas
            .map((t) => t.titulo)
            .nonNulls
            .where((t) => parecido(_texto, t) < 3)
            .firstOrNull;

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
        if (a.temporadas.length > 1)
          '${a.temporadas.length} temporadas'
        else if (a.episodios case final n? when n > 1)
          '$n episodios',
        if (_incluye(a) case final t?) 'incluye $t',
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
