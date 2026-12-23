import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../datos/coleccion.dart';
import '../datos/libros.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';

/// El ISBN entre los códigos leídos, si lo hay. En la contraportada puede haber
/// también una etiqueta de la tienda, y el 977 de las revistas es igual en
/// todos los números, así que no sirve para saber qué tomo es.
String? isbnDe(Iterable<String> codigos) => codigos
    .where(
      (c) => c.length == 13 && (c.startsWith('978') || c.startsWith('979')),
    )
    .firstOrNull;

class Escaner extends StatefulWidget {
  const Escaner({super.key, required this.coleccion});

  final Coleccion coleccion;

  @override
  State<Escaner> createState() => _EscanerState();
}

class _EscanerState extends State<Escaner> {
  final _camara = MobileScannerController(formats: const [BarcodeFormat.ean13]);
  bool _ocupado = false;
  bool _otroCodigo = false;
  String? _ultimo;
  DateTime _ignorarHasta = DateTime(0);

  @override
  void dispose() {
    _camara.dispose();
    super.dispose();
  }

  Future<void> _leido(BarcodeCapture captura) async {
    if (_ocupado) return;
    final codigos = captura.barcodes.map((b) => b.rawValue).nonNulls;
    final isbn = isbnDe(codigos);
    if (isbn == null) {
      if (codigos.isNotEmpty && !_otroCodigo) {
        setState(() => _otroCodigo = true);
      }
      return;
    }
    // El tomo sigue delante al cerrar la hoja: sin esto se abriría otra vez.
    if (isbn == _ultimo && DateTime.now().isBefore(_ignorarHasta)) return;
    _ocupado = true;
    if (_otroCodigo) setState(() => _otroCodigo = false);
    HapticFeedback.mediumImpact();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ResultadoEscaneo(coleccion: widget.coleccion, isbn: isbn),
    );
    _ultimo = isbn;
    _ignorarHasta = DateTime.now().add(const Duration(seconds: 3));
    _ocupado = false;
  }

  Widget _error(BuildContext context, MobileScannerException error) {
    final sinPermiso =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sinPermiso
                    ? 'Para escanear hace falta la cámara. Da permiso a '
                          'Hemeroteca en los ajustes del móvil.'
                    : 'La cámara no responde.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => _camara.start().catchError((_) {}),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Escanear'),
      actions: [
        IconButton(
          tooltip: 'Linterna',
          icon: const Icon(Icons.flashlight_on_outlined),
          onPressed: () => _camara.toggleTorch().catchError((_) {}),
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _camara,
            onDetect: _leido,
            errorBuilder: _error,
            // Tarda un par de segundos en arrancar.
            placeholderBuilder: (_) => const ColoredBox(
              color: Colors.black,
              child: Center(child: CircularProgressIndicator()),
            ),
            overlayBuilder: (_, _) => const _Visor(),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _otroCodigo
                  ? 'Ese código no dice qué tomo es. Busca el que empieza por '
                        '978 o márcalo a mano en la serie.'
                  : 'Apunta al código de barras de la contraportada',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Las cuatro esquinas entre las que poner el código de barras.
class _Visor extends StatelessWidget {
  const _Visor();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: Center(
      child: FractionallySizedBox(
        widthFactor: 0.76,
        child: AspectRatio(
          aspectRatio: 1.7,
          child: CustomPaint(painter: _Esquinas()),
        ),
      ),
    ),
  );
}

class _Esquinas extends CustomPainter {
  const _Esquinas();

  @override
  void paint(Canvas canvas, Size size) {
    const largo = 30.0;
    const radio = Radius.circular(14);
    final trazo = Path();
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (size.width, 0.0, -1.0, 1.0),
      (size.width, size.height, -1.0, -1.0),
      (0.0, size.height, 1.0, -1.0),
    ]) {
      trazo
        ..moveTo(x, y + dy * largo)
        ..lineTo(x, y + dy * radio.y)
        ..arcToPoint(
          Offset(x + dx * radio.x, y),
          radius: radio,
          clockwise: dx == dy,
        )
        ..lineTo(x + dx * largo, y);
    }
    // Borde oscuro debajo: el blanco solo se pierde sobre una portada clara.
    for (final (color, ancho) in [(Colors.black54, 8.0), (Colors.white, 4.0)]) {
      canvas.drawPath(
        trazo,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = ancho,
      );
    }
  }

  @override
  bool shouldRepaint(_Esquinas antes) => false;
}

/// Separado de la cámara para poder probarlo.
class ResultadoEscaneo extends StatefulWidget {
  const ResultadoEscaneo({
    super.key,
    required this.coleccion,
    required this.isbn,
    this.buscar = buscarLibro,
  });

  final Coleccion coleccion;
  final String isbn;

  /// Se cambia en las pruebas para no salir a internet.
  final Future<Pista?> Function(String isbn, List<Serie> series) buscar;

  @override
  State<ResultadoEscaneo> createState() => _ResultadoEscaneoState();
}

class _ResultadoEscaneoState extends State<ResultadoEscaneo> {
  final _tomo = TextEditingController();
  Serie? _serie;
  Pista? _pista;
  bool _buscando = false;
  String? _errorSerie;
  String? _errorTomo;

  Coleccion get _c => widget.coleccion;

  @override
  void initState() {
    super.initState();
    if (_c.buscarIsbn(widget.isbn) == null) _averiguar();
  }

  @override
  void dispose() {
    _tomo.dispose();
    super.dispose();
  }

  Future<void> _averiguar() async {
    _buscando = true;
    final pista = await widget.buscar(widget.isbn, _c.series);
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _pista = pista;
      // Si ya ha empezado a rellenarlo, manda el usuario.
      if (_serie == null && _tomo.text.isEmpty) {
        _serie = pista?.serie;
        _tomo.text = '${pista?.tomo ?? ''}';
      }
    });
  }

  void _elegir(Serie? serie) => setState(() {
    _serie = serie;
    _errorSerie = null;
    if (serie != null && _tomo.text.isEmpty) {
      // Lo más normal es estar mirando el que toca.
      _tomo.text = '${serie.ultimoMio + 1}';
    }
  });

  Future<void> _asociar() async {
    final n = int.tryParse(_tomo.text.trim());
    setState(() {
      _errorSerie = _serie == null ? 'Elige la serie' : null;
      _errorTomo = n == null || n > maximoTomo ? 'Pon el número' : null;
    });
    if (_errorSerie != null || _errorTomo != null) return;
    await _c.recordarIsbn(_serie!.id, n!, widget.isbn);
  }

  Future<void> _corregir(Serie serie) async {
    await _c.olvidarIsbn(serie.id, widget.isbn);
    if (!mounted) return;
    setState(() {
      _serie = null;
      _tomo.clear();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) => SafeArea(
      child: SingleChildScrollView(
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
    ),
  );

  List<Widget> _contenido(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final grande = t.headlineSmall?.copyWith(fontWeight: FontWeight.w900);
    final e = _c.buscarIsbn(widget.isbn);
    if (e != null) {
      final aMano = e.serie.isbns.containsKey(widget.isbn);
      return [
        Text(e.loTengo ? 'Ya lo tienes' : 'Te falta', style: grande),
        const SizedBox(height: 4),
        Text('${e.serie.titulo} ${e.tomo}', style: t.titleMedium),
        const SizedBox(height: 20),
        if (!e.loTengo) ...[
          FilledButton(
            onPressed: () {
              _c.recordarIsbn(e.serie.id, e.tomo, widget.isbn);
              _c.marcar(e.serie.id, e.tomo, tengo: true);
              Navigator.pop(context);
            },
            child: const Text('Marcar como comprado'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Escanear otro'),
        ),
        if (aMano)
          TextButton(
            onPressed: () => _corregir(e.serie),
            child: const Text('No es este tomo'),
          ),
      ];
    }
    final series = _c.series;
    return [
      Text('No conozco este tomo', style: grande),
      const SizedBox(height: 4),
      Text(
        _pista != null
            ? 'Parece «${_pista!.titulo}».'
            : _buscando
            ? 'Buscando qué libro es…'
            : series.isEmpty
            ? 'Añade antes la serie y vuelve a escanearlo.'
            : 'Di cuál es y la próxima vez lo reconozco.',
        style: t.bodyLarge,
      ),
      if (series.isNotEmpty) ...[
        const SizedBox(height: 16),
        DropdownMenu<Serie>(
          // Cambia de clave para enseñar la serie sugerida cuando llega.
          key: ValueKey(_serie?.id),
          initialSelection: _serie,
          expandedInsets: EdgeInsets.zero,
          label: const Text('Serie'),
          errorText: _errorSerie,
          onSelected: _elegir,
          dropdownMenuEntries: [
            for (final s in series)
              DropdownMenuEntry(value: s, label: s.titulo),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tomo,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          decoration: InputDecoration(
            labelText: 'Número de tomo',
            errorText: _errorTomo,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _asociar, child: const Text('Guardar')),
      ],
    ];
  }
}
