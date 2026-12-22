import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../datos/manga_updates.dart';
import '../tema.dart';
import 'portada.dart';
import 'tomo.dart';

/// Al añadir una serie: tocas el último tomo que tienes y se marcan todos los
/// de antes. Si te falta alguno, lo quitas tocándolo.
class ElegirTomos extends StatefulWidget {
  const ElegirTomos({super.key, required this.manga});

  final MangaEncontrado manga;

  @override
  State<ElegirTomos> createState() => _ElegirTomosState();
}

class _ElegirTomosState extends State<ElegirTomos> {
  static const _tanda = 24;

  final _tengo = <int>{};
  late int _hasta = _alMenos(widget.manga.publicados ?? 0);

  static int _alMenos(int n) => n > _tanda ? n : _tanda;

  /// El primer toque rellena muchos: uno detrás de otro.
  bool _cascada = false;

  void _tocar(int n) => setState(() {
    _cascada = _tengo.isEmpty;
    if (_tengo.isEmpty) {
      _tengo.addAll([for (var i = 1; i <= n; i++) i]);
    } else if (!_tengo.remove(n)) {
      _tengo.add(n);
    }
  });

  String get _boton => switch (_tengo.length) {
    0 => 'Añadir sin tomos',
    1 => 'Añadir con 1 tomo',
    final n => 'Añadir con $n tomos',
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = widget.manga;
    final gris = t.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Portada(
                titulo: m.titulo,
                cartel: m.cartel,
                ancho: 112,
                vuelo: m.vuelo,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        m.titulo,
                        style: const TextStyle(
                          fontFamily: letraRotulo,
                          fontSize: 21,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (m.editorial.isNotEmpty) m.editorial,
                        if (m.anio != null) '${m.anio}',
                      ].join(', '),
                      style: t.textTheme.bodyLarge?.copyWith(color: gris),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            _tengo.isEmpty
                ? 'Toca el último tomo que tienes'
                : 'Si te falta alguno, tócalo',
            style: t.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var n = 1; n <= _hasta; n++)
                Tomo(
                  numero: n,
                  titulo: m.titulo,
                  tengo: _tengo.contains(n),
                  retraso: _cascada
                      ? Duration(milliseconds: min((n - 1) * 24, 480))
                      : Duration.zero,
                  alTocar: () => _tocar(n),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (_hasta < 200)
                TextButton(
                  onPressed: () => setState(() => _hasta += _tanda),
                  child: const Text('Ver más tomos'),
                ),
              if (_tengo.isNotEmpty)
                TextButton(
                  onPressed: () => setState(_tengo.clear),
                  child: const Text('Empezar de cero'),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _tengo),
            child: Text(_boton),
          ),
        ),
      ),
    );
  }
}
