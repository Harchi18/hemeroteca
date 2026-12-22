import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../datos/coleccion.dart';
import 'editar_serie.dart';
import 'escaner.dart';
import 'mi_coleccion.dart';
import 'proximos.dart';
import 'tienda.dart';

class Inicio extends StatefulWidget {
  const Inicio({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _pestana = 0;

  Coleccion get _c => widget.coleccion;

  void _avisar(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  void _abrir(Widget pantalla) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => pantalla));

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _c.exportar()));
    if (mounted) _avisar('Copia en el portapapeles. Pégala en un sitio seguro.');
  }

  Future<void> _restaurar() async {
    final campo = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restaurar copia'),
        content: TextField(
          controller: campo,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'Pega aquí la copia',
            helperText: 'Sustituye la colección que tienes ahora',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, campo.text),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (texto == null) return;
    try {
      final n = await _c.importar(texto);
      if (mounted) _avisar('Restauradas $n series');
    } on FormatException catch (e) {
      if (mounted) _avisar('${e.message}. No se ha cambiado nada.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(const ['Qué comprar', 'Mi colección', 'Próximos'][_pestana]),
        actions: [
          IconButton(
            tooltip: 'Escanear un tomo',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => _abrir(Escaner(coleccion: _c)),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Más opciones',
            onSelected: (accion) => accion(),
            itemBuilder: (_) => [
              PopupMenuItem(value: _copiar, child: const Text('Hacer copia')),
              PopupMenuItem(
                value: _restaurar,
                child: const Text('Restaurar copia'),
              ),
            ],
          ),
        ],
      ),
      body: switch (_pestana) {
        0 => Tienda(coleccion: _c),
        1 => MiColeccion(coleccion: _c),
        _ => Proximos(coleccion: _c),
      },
      floatingActionButton: _pestana == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _abrir(EditarSerie(coleccion: _c)),
              icon: const Icon(Icons.add),
              label: const Text('Añadir serie'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shopping_bag_outlined),
            selectedIcon: Icon(Icons.shopping_bag),
            label: 'Comprar',
          ),
          NavigationDestination(
            icon: Icon(Icons.collections_bookmark_outlined),
            selectedIcon: Icon(Icons.collections_bookmark),
            label: 'Colección',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Próximos',
          ),
        ],
      ),
    ),
  );
}
