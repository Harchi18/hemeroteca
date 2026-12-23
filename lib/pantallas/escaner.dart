import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../datos/coleccion.dart';
import '../datos/libros.dart';
import '../datos/red.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';
import 'efectos.dart';
import 'pagina_tomo.dart';
import 'portada.dart';

/// Si las trece cifras cuadran: la última es de control.
bool isbnValido(String isbn) {
  if (!RegExp(r'^97[89]\d{10}$').hasMatch(isbn)) return false;
  var suma = 0;
  for (var i = 0; i < 13; i++) {
    suma += int.parse(isbn[i]) * (i.isEven ? 1 : 3);
  }
  return suma % 10 == 0;
}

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
  // Con la resolución de serie, el código de un tomo pequeño sale borroso.
  final _camara = MobileScannerController(
    formats: const [BarcodeFormat.ean13],
    cameraResolution: const Size(1920, 1080),
    autoZoom: true,
  );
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
    HapticFeedback.mediumImpact();
    await _ensenar(isbn);
  }

  Future<void> _escribir() async {
    _ocupado = true;
    final isbn = await showDialog<String>(
      context: context,
      builder: (_) => const EscribirCodigo(),
    );
    _ocupado = false;
    if (isbn != null && mounted) await _ensenar(isbn);
  }

  Future<void> _ensenar(String isbn) async {
    _ocupado = true;
    if (_otroCodigo) setState(() => _otroCodigo = false);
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
            tapToFocus: true,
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              children: [
                Text(
                  _otroCodigo
                      ? 'Ese código no dice qué tomo es. Busca el que empieza '
                            'por 978 o 979.'
                      : 'Apunta al código de barras de la contraportada',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: _escribir,
                  child: const Text('Escribir el código'),
                ),
              ],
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

/// Para cuando la cámara no puede: está roto, brilla o es muy pequeño.
class EscribirCodigo extends StatefulWidget {
  const EscribirCodigo({super.key});

  @override
  State<EscribirCodigo> createState() => _EscribirCodigoState();
}

class _EscribirCodigoState extends State<EscribirCodigo> {
  final _campo = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _buscar() {
    final isbn = _campo.text.replaceAll(RegExp('[^0-9]'), '');
    if (isbnValido(isbn)) {
      Navigator.pop(context, isbn);
    } else {
      setState(
        () => _error = isbn.length == 13
            ? 'No cuadra: revisa las cifras'
            : 'Son 13 cifras y empiezan por 978 o 979',
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Escribir el código'),
    content: TextField(
      controller: _campo,
      autofocus: true,
      keyboardType: TextInputType.number,
      onSubmitted: (_) => _buscar(),
      decoration: InputDecoration(
        labelText: 'ISBN',
        hintText: '978…',
        errorText: _error,
        errorMaxLines: 2,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _buscar, child: const Text('Buscar tomo')),
    ],
  );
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
  String? _fallo;
  String? _errorSerie;
  String? _errorTomo;

  /// El número que ha puesto la app, no el usuario.
  String? _propuesto;

  /// Se rellena a mano, aunque se sepa qué libro es.
  bool _aMano = false;

  /// Acaba de comprarlo aquí mismo.
  bool _comprado = false;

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
    setState(() {
      _buscando = true;
      _fallo = null;
    });
    Pista? pista;
    String? fallo;
    try {
      pista =
          buscarEnCatalogo(widget.isbn, _c.catalogo, _c.series) ??
          await widget.buscar(widget.isbn, _c.series);
    } on ErrorBusqueda catch (e) {
      fallo = e.mensaje;
    }
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _pista = pista;
      _fallo = fallo;
      if (_tomo.text.isEmpty) {
        // Un libro con un solo código suele ser un tomo único.
        final unico = pista?.edicion.codigos.length == 1;
        _tomo.text = '${pista?.tomo ?? (unico ? 1 : '')}';
      }
      _serie ??= pista?.serie;
    });
    // Se sabe todo: a la próxima, ni pregunta. Y los demás tomos, tampoco.
    if (pista case Pista(:final serie?, tomo: final _?) when !_aMano) {
      await _c.aprenderIsbns(serie.id, _codigos(pista));
    }
  }

  Map<String, int> _codigos(Pista pista) => {
    for (final e in pista.edicion.codigos.entries) e.key: ?e.value,
    widget.isbn: ?pista.tomo,
  };

  void _elegir(Serie? serie) => setState(() {
    _serie = serie;
    _errorSerie = null;
    if (serie != null && (_tomo.text.isEmpty || _tomo.text == _propuesto)) {
      // Lo más normal es estar mirando el que toca.
      _tomo.text = _propuesto = '${serie.ultimoMio + 1}';
    }
  });

  int? _leerTomo() {
    final n = int.tryParse(_tomo.text.trim());
    final bueno = n != null && n <= maximoTomo;
    setState(() => _errorTomo = bueno ? null : 'Pon el número');
    return bueno ? n : null;
  }

  Future<void> _asociar() async {
    final n = _leerTomo();
    setState(() => _errorSerie = _serie == null ? 'Elige la serie' : null);
    if (_serie == null || n == null) return;
    await _c.recordarIsbn(_serie!.id, n, widget.isbn);
  }

  Future<void> _corregir(Serie serie) async {
    setState(() {
      _aMano = true;
      _serie = null;
      _tomo.clear();
    });
    await _c.olvidarIsbn(serie.id, widget.isbn);
  }

  /// La serie no está todavía: se añade con este tomo.
  Future<void> _anadir({required bool comprado}) async {
    final pista = _pista!;
    final n = _leerTomo();
    if (n == null) return;
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    await _c.poner(
      Serie(
        id: id,
        titulo: pista.edicion.titulo,
        editorial: pista.edicion.editorial,
        quiero: comprado ? const {} : {n},
        soloBuscada: !comprado,
        isbns: {widget.isbn: n},
      ),
    );
    await _c.aprenderIsbns(id, _codigos(pista));
    if (comprado) await _comprar(id, n);
  }

  Future<void> _comprar(String id, int tomo) async {
    _comprado = true;
    HapticFeedback.mediumImpact();
    await _c.recordarIsbn(id, tomo, widget.isbn);
    await _c.marcar(id, tomo, tengo: true, comprado: true);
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
    if (e != null) return _conocido(e, t, grande);
    if (_buscando) {
      return [
        Text('Buscando qué tomo es…', style: grande),
        const SizedBox(height: 16),
        const LinearProgressIndicator(),
        const SizedBox(height: 20),
      ];
    }
    final pista = _pista;
    if (pista != null && pista.serie == null && !_aMano) {
      return _nuevo(pista, t, grande);
    }
    return _desconocido(t, grande);
  }

  List<Widget> _conocido(TomoEscaneado e, TextTheme t, TextStyle? grande) {
    final portada = e.serie.portadaDe(e.tomo);
    return [
      Row(
        children: [
          SelloAlMarcar(
            marcado: e.loTengo,
            child: Portada.tomo(e.serie, e.tomo, ancho: 72),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _comprado && e.loTengo
                      ? 'Comprado'
                      : e.loTengo
                      ? 'Ya lo tienes'
                      : 'Te falta',
                  style: grande,
                ),
                const SizedBox(height: 4),
                Text('${e.serie.titulo} ${e.tomo}', style: t.titleMedium),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (!e.loTengo) ...[
        FilledButton(
          onPressed: () => _comprar(e.serie.id, e.tomo),
          child: const Text('Marcar como comprado'),
        ),
        const SizedBox(height: 8),
      ] else if (portada == null) ...[
        FilledButton.tonalIcon(
          onPressed: () => fotografiar(context, _c, e.serie.id, e.tomo),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Poner foto de la portada'),
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Escanear otro'),
      ),
      if (!_comprado)
        TextButton(
          onPressed: () => _corregir(e.serie),
          child: const Text('No es este tomo'),
        ),
    ];
  }

  Widget _campoTomo() => TextField(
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
  );

  List<Widget> _nuevo(Pista pista, TextTheme t, TextStyle? grande) => [
    Text('No tienes esta serie', style: grande),
    const SizedBox(height: 4),
    Text(
      [
        '${pista.edicion.titulo} ${pista.tomo ?? ''}'.trim(),
        if (pista.edicion.editorial.isNotEmpty) pista.edicion.editorial,
      ].join(', '),
      style: t.titleMedium,
    ),
    const SizedBox(height: 16),
    if (pista.tomo == null) ...[_campoTomo(), const SizedBox(height: 16)],
    FilledButton(
      onPressed: () => _anadir(comprado: true),
      child: const Text('Añadirla con este tomo'),
    ),
    const SizedBox(height: 8),
    OutlinedButton(
      onPressed: () => _anadir(comprado: false),
      child: const Text('Apuntarla en Buscados'),
    ),
    if (_c.series.isNotEmpty)
      TextButton(
        onPressed: () => setState(() => _aMano = true),
        child: const Text('Es de una serie que ya tengo'),
      ),
  ];

  List<Widget> _desconocido(TextTheme t, TextStyle? grande) {
    final series = _c.series;
    return [
      Text('No conozco este tomo', style: grande),
      const SizedBox(height: 4),
      Text(
        [
          ?_fallo,
          if (_pista case final p? when p.serie == null || _aMano)
            'Parece «${p.edicion.titulo}».',
          series.isEmpty
              ? 'Añade antes la serie y vuelve a escanearlo.'
              : 'Di cuál es y la próxima vez lo reconozco.',
        ].map((f) => f.endsWith('.') ? f : '$f.').join(' '),
        style: t.bodyLarge,
      ),
      if (_fallo != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _averiguar,
            child: const Text('Reintentar'),
          ),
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
        _campoTomo(),
        const SizedBox(height: 16),
        FilledButton(onPressed: _asociar, child: const Text('Guardar')),
      ],
    ];
  }
}
