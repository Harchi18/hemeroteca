import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../datos/catalogo.dart';
import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';

class EditarSerie extends StatefulWidget {
  const EditarSerie({
    super.key,
    required this.coleccion,
    this.serie,
    this.tituloInicial = '',
  });

  final Coleccion coleccion;
  final Serie? serie;
  final String tituloInicial;

  @override
  State<EditarSerie> createState() => _EditarSerieState();
}

class _EditarSerieState extends State<EditarSerie> {
  final _formulario = GlobalKey<FormState>();
  final _focoTitulo = FocusNode();

  /// Tras el primer intento, los errores se quitan según se corrigen.
  var _repasar = AutovalidateMode.disabled;
  late final _titulo = TextEditingController(
    text: widget.serie?.titulo ?? widget.tituloInicial,
  );
  late final _editorial = TextEditingController(text: widget.serie?.editorial);
  late final _tomos = TextEditingController(
    text: escribirTomos(widget.serie?.tengo ?? {}),
  );
  late final _total = TextEditingController(
    text: widget.serie?.total?.toString(),
  );

  @override
  void dispose() {
    for (final c in [_titulo, _editorial, _tomos, _total]) {
      c.dispose();
    }
    _focoTitulo.dispose();
    super.dispose();
  }

  Iterable<FichaCatalogo> _sugerencias(TextEditingValue v) {
    final texto = normalizar(v.text);
    if (texto.length < 2) return const [];
    return widget.coleccion.catalogo.fichas
        .where((f) => normalizar(f.titulo).contains(texto))
        .take(6);
  }

  String? _validarTitulo(String? texto) {
    final titulo = normalizar(texto ?? '');
    if ((texto ?? '').trim().isEmpty) return 'Escribe el título';
    final repetida = widget.coleccion.series.any(
      (s) =>
          s.id != widget.serie?.id &&
          normalizar(s.titulo) == titulo &&
          normalizar(s.editorial) == normalizar(_editorial.text),
    );
    return repetida ? 'Ya tienes esta serie' : null;
  }

  String? _validarTomos(String? texto) {
    try {
      leerTomos(texto ?? '');
      return null;
    } on FormatException catch (e) {
      return '${e.message}. Prueba con «1-14, 16».';
    }
  }

  String? _validarTotal(String? texto) {
    if (texto == null || texto.trim().isEmpty) return null;
    final n = int.tryParse(texto.trim());
    return n == null || n < 1 || n > 999 ? 'Pon un número de 1 a 999' : null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) {
      setState(() => _repasar = AutovalidateMode.always);
      return;
    }
    // Como está ahora, no como estaba al abrir: el catálogo o la nube pueden
    // haber cambiado cosas mientras.
    final antes = widget.serie;
    final base = antes == null
        ? Serie(id: '${DateTime.now().microsecondsSinceEpoch}', titulo: '')
        : widget.coleccion.porId(antes.id);
    if (base != null) {
      final tengo = leerTomos(_tomos.text);
      await widget.coleccion.poner(
        base.copia(
          titulo: _titulo.text.trim(),
          editorial: _editorial.text.trim(),
          // Si no los ha tocado, valen los de ahora.
          tengo: setEquals(tengo, antes?.tengo) ? base.tengo : tengo,
          total: () => int.tryParse(_total.text.trim()),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.serie == null ? 'Añadir serie' : 'Editar serie'),
    ),
    body: SafeArea(
      top: false,
      child: Form(
        key: _formulario,
        autovalidateMode: _repasar,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Autocomplete<FichaCatalogo>(
              textEditingController: _titulo,
              focusNode: _focoTitulo,
              displayStringForOption: (f) => f.titulo,
              optionsBuilder: _sugerencias,
              onSelected: (f) => _editorial.text = f.editorial,
              fieldViewBuilder: (_, campo, foco, _) => TextFormField(
                controller: campo,
                focusNode: foco,
                autofocus: widget.serie == null && widget.tituloInicial.isEmpty,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Título'),
                validator: _validarTitulo,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _editorial,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Editorial (opcional)',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _tomos,
              decoration: const InputDecoration(
                labelText: 'Tomos que tienes',
                hintText: '1-14, 16',
              ),
              validator: _validarTomos,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _total,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total de tomos (opcional)',
                helperText: 'Solo si la serie ya ha terminado',
              ),
              validator: _validarTotal,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _guardar, child: const Text('Guardar')),
          ],
        ),
      ),
    ),
  );
}
