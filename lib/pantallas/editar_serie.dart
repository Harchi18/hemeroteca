import 'package:flutter/material.dart';

import '../datos/coleccion.dart';
import '../modelo/serie.dart';
import '../modelo/tomos.dart';

class EditarSerie extends StatefulWidget {
  const EditarSerie({super.key, required this.coleccion, this.serie});

  final Coleccion coleccion;
  final Serie? serie;

  @override
  State<EditarSerie> createState() => _EditarSerieState();
}

class _EditarSerieState extends State<EditarSerie> {
  final _formulario = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.serie?.titulo);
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
    super.dispose();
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
    if (!_formulario.currentState!.validate()) return;
    final base =
        widget.serie ??
        Serie(id: '${DateTime.now().microsecondsSinceEpoch}', titulo: '');
    await widget.coleccion.poner(
      base.copia(
        titulo: _titulo.text.trim(),
        editorial: _editorial.text.trim(),
        tengo: leerTomos(_tomos.text),
        total: () => int.tryParse(_total.text.trim()),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.serie == null ? 'Añadir serie' : 'Editar serie'),
    ),
    body: Form(
      key: _formulario,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _titulo,
            autofocus: widget.serie == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Título'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Escribe el título' : null,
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
  );
}
