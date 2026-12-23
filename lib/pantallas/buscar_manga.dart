import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../datos/bne.dart';
import '../datos/coleccion.dart';
import '../datos/kitsu.dart';
import '../datos/manga_updates.dart';
import '../datos/red.dart';
import '../modelo/fusion.dart' show normalizar;
import '../modelo/parecido.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'anadir_manga.dart';
import 'busqueda.dart';
import 'editar_serie.dart';
import 'efectos.dart';
import 'pedir_foto.dart';
import 'portada.dart';

/// Buscar un manga, tocarlo y decir por qué tomo vas. Con [paraCaratula] solo
/// se elige la imagen de una serie que ya está.
class BuscarManga extends StatefulWidget {
  const BuscarManga({
    super.key,
    required this.coleccion,
    this.paraCaratula,
    this.fuente,
    this.cliente,
  });

  final Coleccion coleccion;
  final Serie? paraCaratula;

  /// Solo para las pruebas.
  final MangaUpdates? fuente;
  final http.Client? cliente;

  @override
  State<BuscarManga> createState() => _BuscarMangaState();
}

class _BuscarMangaState extends State<BuscarManga> {
  late final _fuente = widget.fuente ?? MangaUpdates();
  late final _respaldo = Kitsu(cliente: widget.cliente);
  late final _biblioteca = BibliotecaNacional(cliente: widget.cliente);

  /// Solo se ha podido mirar lo que trae la app.
  bool _aMedias = false;

  Coleccion get _c => widget.coleccion;

  @override
  void dispose() {
    if (widget.fuente == null) _fuente.cerrar();
    if (widget.cliente == null) {
      _respaldo.cerrar();
      _biblioteca.cerrar();
    }
    super.dispose();
  }

  Future<List<MangaEncontrado>> _buscar(String texto) async {
    if (widget.paraCaratula != null) return _caratulas(texto);
    final fichas = _c.catalogo.fichas;
    try {
      final primeras = _primerosTomos(texto);
      final web = [
        for (final m in await _fuente.buscar(texto))
          m.con(
            titulo: m.titulo,
            original: m.original,
            cartel:
                (await primeras)[normalizar(m.titulo)] ??
                (await primeras)[normalizar(m.original)],
          ),
      ];
      _aMedias = false;
      final juntos = juntarConCatalogo(texto, fichas, web, hoy: _c.hoy);
      if (juntos.any(
        (m) =>
            parecido(texto, m.titulo) < 3 || parecido(texto, m.original) < 3,
      )) return juntos;
      // Nadie se llama así: puede ser un título que solo existe aquí.
      return [...await _delPais(texto), ...juntos];
    } on ErrorBusqueda {
      // Sin red, al menos lo que trae la app.
      final suyas = juntarConCatalogo(
        texto,
        fichas,
        const [],
        hoy: _c.hoy,
      );
      if (suyas.isNotEmpty) {
        _aMedias = true;
        return suyas;
      }
      // Y si solo falla MangaUpdates, la Biblioteca Nacional.
      final otras = await _delPais(texto);
      if (otras.isEmpty) rethrow;
      return otras;
    }
  }

  /// Las carátulas de Kitsu: MangaUpdates enseña la del último tomo japonés.
  Future<Map<String, String>> _primerosTomos(String texto) async {
    try {
      return await _respaldo.carteles(texto);
    } on ErrorBusqueda {
      return const {};
    }
  }

  /// Ediciones españolas, según la Biblioteca Nacional. No trae carátulas: al
  /// añadirla, la app le busca una.
  Future<List<MangaEncontrado>> _delPais(String texto) async {
    try {
      return mangasDe(texto, await _biblioteca.porTitulo(texto));
    } on ErrorBusqueda {
      return const [];
    }
  }

  /// Todas las imágenes que haya, de los dos sitios.
  Future<List<MangaEncontrado>> _caratulas(String texto) async {
    ErrorBusqueda? fallo;
    Future<List<MangaEncontrado>> probar(
      Future<List<MangaEncontrado>> busqueda,
    ) async {
      try {
        return await busqueda;
      } on ErrorBusqueda catch (e) {
        fallo = e;
        return const [];
      }
    }

    final (unas, otras) = await (
      probar(_fuente.buscar(texto)),
      probar(_respaldo.mangas(texto)),
    ).wait;
    final tomos = _deTusTomos(widget.paraCaratula!);
    if (tomos.isEmpty && unas.isEmpty && otras.isEmpty && fallo != null) {
      throw fallo!;
    }
    final fuera = ordenar(
      texto,
      [
        for (final m in unas.followedBy(otras))
          if (m.cartel != null) m,
      ],
      titulo: (m) => m.titulo,
      fama: (m) => m.votos,
    );
    return [...tomos, ...fuera];
  }

  /// Las portadas españolas, que son las que suelen querer.
  static List<MangaEncontrado> _deTusTomos(Serie s) => [
    for (var n = s.primerTomo; n <= s.tomosVisibles; n++)
      if (s.portadaDe(n) case final portada?)
        MangaEncontrado(
          titulo: 'Tomo $n',
          editorial: s.editorial,
          cartel: portada,
        ),
  ];

  Future<void> _elegir(MangaEncontrado m) async {
    final serie = widget.paraCaratula;
    if (serie != null) {
      Navigator.pop(context);
      return _c.ponerCaratula(
        serie.id,
        m.cartel,
        m.id ?? serie.mangaUpdatesId,
        mia: true,
      );
    }
    await anadirManga(
      context,
      _c,
      m,
      total: m.id == null ? null : _siSePuede(_fuente.tomosEnTotal(m.id!)),
      enEspana: m.portadas.isEmpty ? _siSePuede(_enEspana(m)) : null,
    );
  }

  /// Es solo una ayuda: si falla, se elige igual.
  static Future<T?> _siSePuede<T>(Future<T?> pregunta) async {
    try {
      return await pregunta;
    } on ErrorBusqueda {
      return null;
    }
  }

  /// Lo que sabe la Biblioteca Nacional de la edición española: las portadas de
  /// algunos tomos. No sirve para saber cuántos hay, porque va incompleta.
  Future<MangaEncontrado?> _enEspana(MangaEncontrado m) async {
    for (final t in {...variantes(m.titulo), ...variantes(m.original)}) {
      final suyas = [
        for (final e in mangasDe(t, await _biblioteca.porTitulo(t)))
          if (parecido(t, e.titulo) == 0 && e.portadas.isNotEmpty) e,
      ];
      if (suyas.isEmpty) continue;
      return suyas.reduce(
        (a, b) => b.portadas.length > a.portadas.length ? b : a,
      );
    }
    return null;
  }

  Future<void> _foto(Serie serie) async {
    final foto = await pedirFoto(context);
    if (foto == null) return;
    await _c.ponerCaratula(serie.id, foto, serie.mangaUpdatesId, mia: true);
    if (mounted) Navigator.pop(context);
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
          ? 'No he podido conectar: solo salen las series que trae la app.'
          : null,
      clave: (m) => m.vuelo,
      fuente: 'MangaUpdates',
      pagina: Uri.https('www.mangaupdates.com'),
      boton: serie == null
          ? ('Añadir a mano', _aMano)
          : ('Poner mi foto', (_) => _foto(serie)),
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
        marcado: mia != null && !mia.soloBuscada,
        child: Portada(
          titulo: m.titulo,
          cartel: m.portada ?? m.miniatura ?? m.cartel,
          respaldo: m.miniatura ?? m.cartel,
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
      nota: mia == null
          ? null
          : mia.soloBuscada
          ? 'La buscas'
          : 'La tienes: ${cuantosTomos(mia)}',
      alTocar: () => _elegir(m),
    );
  }
}
