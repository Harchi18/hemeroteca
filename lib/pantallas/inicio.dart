import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/avisos.dart';
import '../datos/caratulas.dart';
import '../datos/coleccion.dart';
import '../datos/sincronizador.dart';
import 'buscados.dart';
import 'buscar_anime.dart';
import 'buscar_manga.dart';
import 'efectos.dart';
import 'escaner.dart';
import 'listas.dart';
import 'mi_coleccion.dart';
import 'mis_animes.dart';
import 'novedades.dart';
import 'pantalla_ajustes.dart';
import 'pantalla_estadisticas.dart';
import 'pestanas.dart';
import 'por_leer.dart';
import 'proximos.dart';
import 'tienda.dart';

enum _Pestana {
  comprar(
    'Qué comprar',
    'Comprar',
    Icons.shopping_bag_outlined,
    Icons.shopping_bag,
  ),
  manga(
    'Mi manga',
    'Manga',
    Icons.collections_bookmark_outlined,
    Icons.collections_bookmark,
  ),
  leer('Lectura', 'Leer', Icons.menu_book_outlined, Icons.menu_book),
  novedades(
    'Novedades',
    'Novedades',
    Icons.new_releases_outlined,
    Icons.new_releases,
  ),
  anime('Mi anime', 'Anime', Icons.live_tv_outlined, Icons.live_tv);

  const _Pestana(this.titulo, this.nombre, this.icono, this.iconoActivo);
  final String titulo;
  final String nombre;
  final IconData icono;
  final IconData iconoActivo;
}

class Inicio extends StatefulWidget {
  const Inicio({
    super.key,
    required this.coleccion,
    required this.ajustes,
    required this.avisador,
    required this.sincronizador,
    this.caratulas,
    this.alVolver,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;
  final Avisador avisador;
  final Sincronizador sincronizador;
  final Caratulas? caratulas;
  final VoidCallback? alVolver;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  _Pestana _pestana = _Pestana.comprar;

  /// Y no en Buscados ni en Listas, donde «Añadir manga» confunde.
  bool _enEstanteria = true;
  late final AppLifecycleListener _ciclo;

  Coleccion get _c => widget.coleccion;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onResume: () {
        // Puede ser otro día: lo que ayer no había salido hoy sí.
        setState(() {});
        widget.alVolver?.call();
      },
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  void _abrir(Widget pantalla) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => pantalla));

  Widget _avisoIlegibles(String datos) => MaterialBanner(
    content: const Text(
      'No he podido leer tu colección. Los datos están guardados aparte: '
      'cópialos antes de seguir.',
    ),
    actions: [
      TextButton(
        onPressed: () => Clipboard.setData(ClipboardData(text: datos)),
        child: const Text('Copiar datos'),
      ),
      TextButton(
        onPressed: _c.descartarIlegibles,
        child: const Text('Ya los tengo'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_c, widget.ajustes]),
    builder: (context, _) => PopScope(
      // Atrás vuelve a la primera pestaña antes de salir.
      canPop: _pestana == _Pestana.comprar,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) setState(() => _pestana = _Pestana.comprar);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_pestana.titulo),
          actions: [
            IconButton(
              tooltip: 'Escanear un tomo',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _abrir(Escaner(coleccion: _c)),
            ),
            IconButton(
              tooltip: 'Ajustes',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => _abrir(
                PantallaAjustes(
                  coleccion: _c,
                  ajustes: widget.ajustes,
                  sincronizador: widget.sincronizador,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_c.datosIlegibles case final datos?) _avisoIlegibles(datos),
            Expanded(
              child: AnimatedSwitcher(
                duration: Duration(
                  milliseconds: sinMovimiento(context) ? 0 : 240,
                ),
                switchInCurve: const Interval(0.3, 1, curve: Curves.easeOut),
                switchOutCurve: const Interval(0.7, 1, curve: Curves.easeIn),
                layoutBuilder: (actual, anteriores) => Stack(
                  fit: StackFit.expand,
                  children: [...anteriores, ?actual],
                ),
                transitionBuilder: (hijo, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.97, end: 1).animate(a),
                    // La que se va no puede competir por las carátulas.
                    child: HeroMode(
                      enabled: hijo.key == ValueKey(_pestana),
                      child: hijo,
                    ),
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_pestana),
                  child: switch (_pestana) {
                    _Pestana.comprar => Tienda(coleccion: _c),
                    _Pestana.manga => ConPestanas(
                      alCambiar: (i) => setState(() => _enEstanteria = i == 0),
                      pestanas: [
                        ('Estantería', MiColeccion(coleccion: _c)),
                        ('Buscados', Buscados(coleccion: _c)),
                        ('Listas', Listas(coleccion: _c)),
                      ],
                    ),
                    _Pestana.leer => ConPestanas(
                      pestanas: [
                        ('Por leer', PorLeer(coleccion: _c)),
                        ('Estadísticas', PantallaEstadisticas(coleccion: _c)),
                      ],
                    ),
                    _Pestana.anime => MisAnimes(
                      coleccion: _c,
                      ajustes: widget.ajustes,
                    ),
                    _Pestana.novedades => ConPestanas(
                      pestanas: [
                        (
                          'Todo lo que sale',
                          Novedades(coleccion: _c, caratulas: widget.caratulas),
                        ),
                        (
                          'Lo que sigues',
                          Proximos(
                            coleccion: _c,
                            ajustes: widget.ajustes,
                            avisador: widget.avisador,
                          ),
                        ),
                      ],
                    ),
                  },
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: switch (_pestana) {
          _Pestana.leer || _Pestana.novedades => null,
          _Pestana.manga when !_enEstanteria => null,
          _Pestana.anime => FloatingActionButton.extended(
            // Con cosas en la lista, el nombre taparía demasiado.
            isExtended: _c.numeroDeAnimes == 0,
            tooltip: 'Añadir anime',
            onPressed: () =>
                _abrir(BuscarAnime(coleccion: _c, ajustes: widget.ajustes)),
            icon: const Icon(Icons.add),
            label: const Text('Añadir anime'),
          ),
          _ => FloatingActionButton.extended(
            // Con cosas en la lista, el nombre taparía demasiado.
            isExtended: _c.numeroDeSeries == 0,
            tooltip: 'Añadir manga',
            onPressed: () => _abrir(BuscarManga(coleccion: _c)),
            icon: const Icon(Icons.add),
            label: const Text('Añadir manga'),
          ),
        },
        // Cinco nombres no caben más grandes; el icono ya lo es.
        bottomNavigationBar: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: NavigationBar(
            selectedIndex: _pestana.index,
            onDestinationSelected: (i) =>
                setState(() {
                _pestana = _Pestana.values[i];
                _enEstanteria = true;
              }),
            destinations: [
              for (final p in _Pestana.values)
                NavigationDestination(
                  icon: Icon(p.icono),
                  selectedIcon: Icon(p.iconoActivo),
                  label: p.nombre,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
