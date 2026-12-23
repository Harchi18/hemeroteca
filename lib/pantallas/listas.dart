import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../modelo/lista.dart';
import '../tema.dart';
import 'detalle_serie.dart';
import 'editar_anime.dart';
import 'portada.dart';

String _cuantas(int n) => switch (n) {
  0 => 'Vacía',
  1 => '1 título',
  _ => '$n títulos',
};

/// Pide el nombre de una lista. Null si se echa atrás.
Future<String?> _pedirNombre(BuildContext context, {String actual = ''}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _DialogoNombre(actual: actual),
    );

class _DialogoNombre extends StatefulWidget {
  const _DialogoNombre({required this.actual});

  final String actual;

  @override
  State<_DialogoNombre> createState() => _DialogoNombreState();
}

class _DialogoNombreState extends State<_DialogoNombre> {
  late final _campo = TextEditingController(text: widget.actual);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _guardar() {
    final nombre = _campo.text.trim();
    if (nombre.isNotEmpty) Navigator.pop(context, nombre);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.actual.isEmpty ? 'Crear lista' : 'Cambiar nombre'),
    content: TextField(
      controller: _campo,
      autofocus: true,
      maxLength: 40,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _guardar(),
      decoration: const InputDecoration(
        labelText: 'Nombre',
        hintText: 'Para regalar',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _guardar, child: const Text('Guardar')),
    ],
  );
}

/// Crea una lista y devuelve su `id`, o null si se echa atrás.
Future<String?> crearLista(BuildContext context, Coleccion coleccion) async {
  final nombre = await _pedirNombre(context);
  if (nombre == null) return null;
  final id = '${DateTime.now().microsecondsSinceEpoch}';
  await coleccion.ponerLista(Lista(id: id, nombre: nombre));
  return id;
}

class Listas extends StatelessWidget {
  const Listas({super.key, required this.coleccion});

  final Coleccion coleccion;

  void _abrir(BuildContext context, String id) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PaginaLista(coleccion: coleccion, id: id),
    ),
  );

  Future<void> _crear(BuildContext context) async {
    final id = await crearLista(context, coleccion);
    if (id != null && context.mounted) _abrir(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final listas = coleccion.listas;
    final boton = OutlinedButton.icon(
      onPressed: () => _crear(context),
      icon: const Icon(Icons.playlist_add),
      label: const Text('Crear lista'),
    );
    if (listas.isEmpty) {
      return Vacio(
        titulo: 'Sin listas todavía',
        detalle:
            'Junta manga y anime como quieras: favoritos, para prestar, para '
            'releer…',
        accion: boton,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        for (final l in listas)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Tarjeta(
              coleccion: coleccion,
              lista: l,
              alTocar: () => _abrir(context, l.id),
            ),
          ),
        Align(alignment: Alignment.centerLeft, child: boton),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.coleccion,
    required this.lista,
    required this.alTocar,
  });

  final Coleccion coleccion;
  final Lista lista;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final dentro = coleccion.contenido(lista);
    return Material(
      color: papelDe(lista.nombre),
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lista.nombre,
                      style: const TextStyle(
                        color: tinta,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _cuantas(dentro.length),
                      style: const TextStyle(color: tinta, fontSize: 14),
                    ),
                  ],
                ),
              ),
              // Las portadas, una encima de otra como en un montón.
              SizedBox(
                width: 96,
                height: 66,
                child: Stack(
                  children: [
                    for (final (i, x)
                        in dentro.take(3).indexed.toList().reversed)
                      Positioned(
                        right: i * 24,
                        child: Portada(
                          titulo: x.titulo,
                          cartel: x.cartel,
                          ancho: 44,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PaginaLista extends StatelessWidget {
  const PaginaLista({super.key, required this.coleccion, required this.id});

  final Coleccion coleccion;
  final String id;

  Future<void> _renombrar(BuildContext context, Lista l) async {
    final nombre = await _pedirNombre(context, actual: l.nombre);
    final ahora = coleccion.listaPorId(id);
    if (nombre != null && ahora != null) {
      await coleccion.ponerLista(ahora.copia(nombre: nombre));
    }
  }

  void _borrar(BuildContext context, Lista l) {
    // El aviso tiene que verse en la pantalla de la que se viene.
    avisar(
      context,
      'Lista «${l.nombre}» borrada',
      deshacer: () => coleccion.ponerLista(l),
    );
    Navigator.pop(context);
    coleccion.quitarLista(l.id);
  }

  void _anadir(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: ListenableBuilder(
        listenable: coleccion,
        builder: (context, _) {
          final l = coleccion.listaPorId(id);
          if (l == null) return const SizedBox.shrink();
          return ListView(
            children: [
              for (final s in coleccion.series)
                CheckboxListTile(
                  secondary: Portada(
                    titulo: s.titulo,
                    cartel: s.cartel,
                    ancho: 32,
                  ),
                  title: Text(s.titulo),
                  value: l.series.contains(s.id),
                  onChanged: (_) => coleccion.enLista(l.id, serie: s.id),
                ),
              for (final a in coleccion.animes)
                CheckboxListTile(
                  secondary: Portada(
                    titulo: a.titulo,
                    cartel: a.cartel,
                    ancho: 32,
                  ),
                  title: Text(a.titulo),
                  subtitle: const Text('Anime'),
                  value: l.animes.contains(a.id),
                  onChanged: (_) => coleccion.enLista(l.id, anime: a.id),
                ),
            ],
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: coleccion,
    builder: (context, _) {
      final l = coleccion.listaPorId(id);
      if (l == null) return const Scaffold();
      final dentro = coleccion.contenido(l);
      return Scaffold(
        appBar: AppBar(
          title: Text(l.nombre),
          actions: [
            IconButton(
              tooltip: 'Cambiar nombre',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _renombrar(context, l),
            ),
            IconButton(
              tooltip: 'Borrar lista',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _borrar(context, l),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _anadir(context),
          icon: const Icon(Icons.add),
          label: const Text('Añadir títulos'),
        ),
        body: dentro.isEmpty
            ? const Vacio(
                titulo: 'Lista vacía',
                detalle: 'Mete aquí lo que quieras de tu manga y tu anime.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 96),
                children: [
                  for (final x in dentro)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Portada(
                        titulo: x.titulo,
                        cartel: x.cartel,
                        ancho: 38,
                      ),
                      title: Text(
                        x.titulo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        x.serie != null
                            ? cuantosTomos(x.serie!)
                            : x.anime!.tipo.nombre,
                      ),
                      trailing: IconButton(
                        tooltip: 'Sacar de la lista: ${x.titulo}',
                        icon: const Icon(Icons.close),
                        onPressed: () => coleccion.enLista(
                          l.id,
                          serie: x.serie?.id,
                          anime: x.anime?.id,
                        ),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => x.serie != null
                              ? DetalleSerie(
                                  coleccion: coleccion,
                                  id: x.serie!.id,
                                )
                              : EditarAnime(
                                  coleccion: coleccion,
                                  anime: x.anime,
                                ),
                        ),
                      ),
                    ),
                ],
              ),
      );
    },
  );
}

/// Desde la ficha de una serie: en qué listas está.
Future<void> elegirListas(
  BuildContext context,
  Coleccion coleccion,
  String serie,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (hoja) => SafeArea(
    child: ListenableBuilder(
      listenable: coleccion,
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in coleccion.listas)
              CheckboxListTile(
                title: Text(l.nombre),
                value: l.series.contains(serie),
                onChanged: (_) => coleccion.enLista(l.id, serie: serie),
              ),
            ListTile(
              leading: const Icon(Icons.playlist_add),
              title: const Text('Crear lista'),
              onTap: () async {
                final id = await crearLista(context, coleccion);
                if (id != null) await coleccion.enLista(id, serie: serie);
              },
            ),
          ],
        ),
      ),
    ),
  ),
);
