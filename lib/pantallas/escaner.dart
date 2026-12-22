import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';

class Escaner extends StatefulWidget {
  const Escaner({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  State<Escaner> createState() => _EscanerState();
}

class _EscanerState extends State<Escaner> {
  final _camara = MobileScannerController(formats: const [BarcodeFormat.ean13]);
  bool _ocupado = false;

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  Future<void> _leido(BarcodeCapture captura) async {
    final codigo = captura.barcodes.firstOrNull?.rawValue;
    // Los libros empiezan por 978 o 979; el resto son otros productos.
    if (_ocupado || codigo == null || !codigo.startsWith('97')) return;
    _ocupado = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          ResultadoEscaneo(coleccion: widget.coleccion, isbn: codigo),
    );
    _ocupado = false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escanear')),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(controller: _camara, onDetect: _leido),
        ),
        const SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Apunta al código de barras de la contraportada'),
          ),
        ),
      ],
    ),
  );
}

/// Separado de la cámara para poder probarlo.
class ResultadoEscaneo extends StatefulWidget {
  const ResultadoEscaneo({
    super.key,
    required this.coleccion,
    required this.isbn,
  });

  final Coleccion coleccion;
  final String isbn;

  @override
  State<ResultadoEscaneo> createState() => _ResultadoEscaneoState();
}

class _ResultadoEscaneoState extends State<ResultadoEscaneo> {
  Serie? _serie;
  final _tomo = TextEditingController();

  Coleccion get _c => widget.coleccion;

  @override
  void dispose() {
    _tomo.dispose();
    super.dispose();
  }

  Future<void> _asociar() async {
    final n = int.tryParse(_tomo.text.trim());
    if (_serie == null || n == null || n < 1 || n > 999) return;
    await _c.recordarIsbn(_serie!.id, n, widget.isbn);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _contenido(context),
      ),
    ),
  );

  List<Widget> _contenido(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final grande = t.headlineSmall?.copyWith(fontWeight: FontWeight.w900);
    final e = _c.buscarIsbn(widget.isbn);
    if (e != null) {
      return [
        Text(e.loTengo ? 'Ya lo tienes' : 'Te falta', style: grande),
        const SizedBox(height: 4),
        Text('${e.serie.titulo} ${e.tomo}', style: t.titleMedium),
        const SizedBox(height: 20),
        if (!e.loTengo) ...[
          FilledButton(
            onPressed: () async {
              await _c.cambiarTengo(e.serie.id, e.tomo);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Marcar comprado'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Escanear otro'),
        ),
      ];
    }
    final series = _c.series;
    return [
      Text('Tomo nuevo para la app', style: grande),
      const SizedBox(height: 4),
      Text(
        series.isEmpty
            ? 'Añade antes la serie y vuelve a escanearlo.'
            : 'Di cuál es y lo reconocerá la próxima vez.',
        style: t.bodyLarge,
      ),
      if (series.isNotEmpty) ...[
        const SizedBox(height: 16),
        DropdownMenu<Serie>(
          expandedInsets: EdgeInsets.zero,
          label: const Text('Serie'),
          onSelected: (s) => setState(() => _serie = s),
          dropdownMenuEntries: [
            for (final s in series) DropdownMenuEntry(value: s, label: s.titulo),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tomo,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Número de tomo'),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _asociar, child: const Text('Comprobar')),
      ],
    ];
  }
}
