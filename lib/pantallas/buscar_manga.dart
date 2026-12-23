import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../datos/manga_updates.dart';
import '../datos/red.dart';
import '../modelo/parecido.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'busqueda.dart';
import 'detalle_serie.dart';
import 'editar_serie.dart';
import 'efectos.dart';
import 'elegir_tomos.dart';
import 'portada.dart';

/// Buscar un manga, tocarlo y decir por qué tomo vas. Con [paraCaratula] solo
/// se elige la imagen de una serie que ya está.
class BuscarManga extends StatefulWidget {
  const BuscarManga({
    super.key,
    required this.coleccion,
    this.paraCaratula,
    this.fuente,
  });

  final Coleccion coleccion;
  final Serie? paraCaratula;

  /// Solo para las pruebas.
  final MangaUpdates? fuente;

  @override
  State<BuscarManga> createState() => _BuscarMangaState();
}

class _BuscarMangaState extends State<BuscarManga> {
  late final _fuente = widget.fuente ?? MangaUpdates();

  /// Solo se ha podido mirar lo que trae la app.
  bool _aMedias = false;

  Coleccion get _c => widget.coleccion;

  @override
  void dispose() {
    if (widget.fuente == null) _fuente.cerrar();
    super.dispose();
  }

  Future<List<MangaEncontrado>> _buscar(String texto) async {
    if (widget.paraCaratula != null) {
      return [
        for (final m in await _fuente.buscar(texto))
          if (m.cartel != null) m,
      ];
    }
    final fichas = _c.catalogo.fichas;
    try {
      final web = await _fuente.buscar(texto);
      _aMedias = false;
      return juntarConCatalogo(texto, fichas, web);
    } on ErrorBusqueda {
      // Sin red, al menos lo que trae la app.
      final suyas = juntarConCatalogo(texto, fichas, const []);
      if (suyas.isEmpty) rethrow;
      _aMedias = true;
      return suyas;
    }
  }

  Future<void> _elegir(MangaEncontrado m) async {
    final serie = widget.paraCaratula;
    if (serie != null) {
      Navigator.pop(context);
      return _c.ponerCaratula(serie.id, m.cartel, m.id);
    }
    final mia = _c.serieComo(m.titulo, m.editorial);
    if (mia != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DetalleSerie(coleccion: _c, id: mia.id),
        ),
      );
      return;
    }
    final elegido = await Navigator.of(context).push(
      MaterialPageRoute<TomosElegidos>(
        builder: (_) => ElegirTomos(
          manga: m,
          total: m.id == null ? null : _fuente.tomosEnTotal(m.id!),
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    avisar(
      context,
      '${m.titulo}, en tu colección',
      deshacer: () => _c.quitar(id),
    );
    await _c.poner(
      Serie(
        id: id,
        titulo: m.titulo,
        editorial: m.editorial,
        tengo: elegido.tengo,
        total: elegido.total,
        cartel: m.cartel,
        mangaUpdatesId: m.id,
      ),
    );
  }

  void _aMano(String texto) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => EditarSerie(coleccion: _c, tituloInicial: texto),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final serie = widget.paraCaratula;
    return PantallaBusqueda<MangaEncontrado>(
      titulo: serie == null ? 'Añadir manga' : 'Elegir carátula',
      inicial: serie == null ? '' : variantes(serie.titulo).last,
      pista: 'Vale en español, en inglés o en japonés.',
      buscar: _buscar,
      aviso: () => _aMedias
          ? 'No he podido conectar: solo salen las series con fechas.'
          : null,
      clave: (m) => m.vuelo,
      fuente: 'MangaUpdates',
      pagina: Uri.https('www.mangaupdates.com'),
      alAnadirAMano: serie == null ? _aMano : null,
      fila: (context, m) =>
          ListenableBuilder(listenable: _c, builder: (context, _) => _fila(m)),
    );
  }

  Widget _fila(MangaEncontrado m) {
    final mia = widget.paraCaratula == null
        ? _c.serieComo(m.titulo, m.editorial)
        : null;
    return FilaResultado(
      portada: SelloAlMarcar(
        marcado: mia != null,
        child: Portada(
          titulo: m.titulo,
          cartel: m.miniatura ?? m.cartel,
          ancho: 60,
          vuelo: m.vuelo,
        ),
      ),
      titulo: m.titulo,
      detalle: [
        if (m.original.isNotEmpty && parecido(m.titulo, m.original) != 0)
          m.original,
        if (m.editorial.isNotEmpty) m.editorial,
        if (m.anio != null) '${m.anio}',
      ].join(', '),
      nota: mia == null ? null : 'La tienes: ${cuantosTomos(mia)}',
      alTocar: () => _elegir(m),
    );
  }
}
