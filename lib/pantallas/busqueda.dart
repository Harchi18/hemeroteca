import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../datos/red.dart';
import '../tema.dart';

/// Lo común a buscar manga y anime: el campo, la espera, los errores y la
/// lista. Busca solo mientras se escribe.
class PantallaBusqueda<T> extends StatefulWidget {
  const PantallaBusqueda({
    super.key,
    required this.titulo,
    required this.buscar,
    required this.fila,
    required this.clave,
    required this.pista,
    required this.fuente,
    required this.pagina,
    this.inicial = '',
    this.alAnadirAMano,
    this.aviso,
  });

  final String titulo;
  final Future<List<T>> Function(String texto) buscar;
  final Widget Function(BuildContext, T) fila;

  /// Lo que distingue a un resultado de otro.
  final String Function(T) clave;

  /// De quién son los datos, para citarla al final de la lista.
  final String fuente;
  final Uri pagina;

  /// Lo que se lee antes de escribir nada.
  final String pista;
  final String inicial;
  final void Function(String texto)? alAnadirAMano;

  /// Algo que contar encima de los resultados, si lo hay.
  final String? Function()? aviso;

  @override
  State<PantallaBusqueda<T>> createState() => _PantallaBusquedaState<T>();
}

class _PantallaBusquedaState<T> extends State<PantallaBusqueda<T>> {
  late final _campo = TextEditingController(text: widget.inicial);
  Timer? _espera;
  int _turno = 0;
  bool _buscando = false;
  String? _error;
  List<T>? _resultados;

  @override
  void initState() {
    super.initState();
    if (widget.inicial.isNotEmpty) _buscar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _campo.dispose();
    super.dispose();
  }

  void _escrito(String texto) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 500), _buscar);
  }

  Future<void> _buscar() async {
    _espera?.cancel();
    final texto = _campo.text.trim();
    // Si llega tarde la respuesta de una búsqueda anterior, se tira.
    final turno = ++_turno;
    if (texto.length < 2) {
      setState(() {
        _resultados = null;
        _error = null;
        _buscando = false;
      });
      return;
    }
    setState(() {
      _buscando = true;
      _error = null;
    });
    List<T>? encontrados;
    String? error;
    try {
      encontrados = await widget.buscar(texto);
    } on ErrorBusqueda catch (e) {
      error = e.mensaje;
    } catch (_) {
      error = '${widget.fuente} ha respondido algo que no entiendo';
    }
    if (!mounted || turno != _turno) return;
    setState(() {
      _buscando = false;
      _error = error;
      _resultados = encontrados;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.titulo)),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _campo,
            autofocus: widget.inicial.isEmpty,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            onChanged: _escrito,
            onSubmitted: (_) => _buscar(),
            decoration: InputDecoration(
              labelText: 'Título',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder(
                valueListenable: _campo,
                builder: (_, v, _) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Borrar texto',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _campo.clear();
                          _buscar();
                        },
                      ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 4,
          child: _buscando ? const LinearProgressIndicator() : null,
        ),
        Expanded(child: _lista()),
      ],
    ),
    bottomNavigationBar: widget.alAnadirAMano == null
        ? null
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: OutlinedButton(
                onPressed: () => widget.alAnadirAMano!(_campo.text.trim()),
                child: const Text('Añadir a mano'),
              ),
            ),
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
    if (lista == null) {
      return _buscando
          ? const _Esqueleto()
          : Vacio(titulo: 'Busca por título', detalle: widget.pista);
    }
    if (lista.isEmpty) {
      return const Vacio(
        titulo: 'Sin resultados',
        detalle: 'Prueba con el título en inglés o en japonés.',
      );
    }
    final aviso = widget.aviso?.call();
    return AnimatedOpacity(
      opacity: _buscando ? 0.45 : 1,
      duration: const Duration(milliseconds: 180),
      child: Column(
        children: [
          if (aviso != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(aviso)),
                  TextButton(
                    onPressed: _buscar,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          Expanded(child: _filas(lista)),
        ],
      ),
    );
  }

  Widget _filas(List<T> lista) => ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: lista.length + 1,
        itemBuilder: (context, i) => i == lista.length
            ? Center(
                child: TextButton(
                  onPressed: () => launchUrl(
                    widget.pagina,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text('Resultados de ${widget.fuente}'),
                ),
              )
            : KeyedSubtree(
                key: ValueKey(widget.clave(lista[i])),
                child: widget.fila(context, lista[i]),
              ),
      );
}

/// Huecos con la forma de los resultados mientras llegan los primeros.
class _Esqueleto extends StatelessWidget {
  const _Esqueleto();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline.withValues(alpha: 0.18);
    Widget hueco(double? ancho, double alto) => Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return ExcludeSemantics(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final ancho in const [190.0, 140.0, 220.0, 160.0, 200.0, 130.0])
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  hueco(60, 90),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [hueco(ancho, 16), hueco(ancho * 0.5, 12)],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Un resultado: carátula, título, datos y, a la derecha, lo que se puede
/// hacer sin salir de la lista.
class FilaResultado extends StatelessWidget {
  const FilaResultado({
    super.key,
    required this.portada,
    required this.titulo,
    required this.detalle,
    required this.alTocar,
    this.nota,
    this.acciones = const [],
  });

  final Widget portada;
  final String titulo;
  final String detalle;

  /// «La tienes: 6 tomos». Va destacado.
  final String? nota;
  final VoidCallback alTocar;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            portada,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  if (detalle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        detalle,
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (nota != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        nota!,
                        style: t.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ...acciones,
          ],
        ),
      ),
    );
  }
}
