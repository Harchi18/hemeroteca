import 'package:material_ui/material_ui.dart';

import '../datos/caratulas.dart';
import '../datos/catalogo.dart';
import '../datos/coleccion.dart';
import '../datos/manga_updates.dart';
import '../modelo/fechas.dart';
import '../modelo/ficha_tomo.dart';
import '../modelo/fusion.dart' show mismaEditorial;
import '../modelo/portada_isbn.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'anadir_manga.dart';
import 'efectos.dart';
import 'portada.dart';

/// Todo lo que sale en España, semana a semana.
class Novedades extends StatefulWidget {
  const Novedades({super.key, required this.coleccion, this.caratulas});

  final Coleccion coleccion;
  final Caratulas? caratulas;

  @override
  State<Novedades> createState() => _NovedadesState();
}

class _NovedadesState extends State<Novedades> {
  String? _editorial;

  Coleccion get _c => widget.coleccion;

  /// El lunes de la semana de [d].
  static DateTime _lunes(DateTime d) =>
      DateTime(d.year, d.month, d.day - d.weekday + 1);

  String _semana(DateTime lunes) {
    final esta = _lunes(_c.hoy);
    return switch (diasHasta(lunes, esta)) {
      -7 => 'La semana pasada',
      0 => 'Esta semana',
      7 => 'La semana que viene',
      _ => 'Semana del ${diaYMes(lunes)}',
    };
  }

  Future<void> _querer(FichaCatalogo f, int tomo) async {
    final serie = _c.series.where(f.es).firstOrNull;
    if (serie == null) {
      return _c.poner(
        Serie(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          titulo: f.titulo,
          editorial: f.editorial,
          quiero: {tomo},
          soloBuscada: true,
          cartel: widget.caratulas?.de(f.titulo),
        ),
      );
    }
    if (!serie.quiero.contains(tomo)) {
      return _c.querer(serie.id, tomo, quiero: true);
    }
    avisar(
      context,
      'Ya no buscas ${f.titulo} $tomo',
      deshacer: () => _c.reponer(serie, tomo),
    );
    await _c.dejarDeBuscar(serie.id, tomo);
  }

  @override
  Widget build(BuildContext context) {
    final caratulas = widget.caratulas;
    return ListenableBuilder(
      listenable: caratulas == null ? _c : Listenable.merge([_c, caratulas]),
      builder: (context, _) => _lista(context),
    );
  }

  Widget _lista(BuildContext context) {
    final desde = _lunes(_c.hoy).subtract(const Duration(days: 7));
    final salidas =
        [
          for (final f in _c.catalogo.fichas)
            for (final l in f.lanzamientos)
              if (diasHasta(l.fecha, desde) >= 0) (f, l),
        ]..sort((a, b) {
          final dia = a.$2.fecha.compareTo(b.$2.fecha);
          return dia != 0 ? dia : a.$1.titulo.compareTo(b.$1.titulo);
        });
    if (salidas.isEmpty) {
      return const Vacio(
        titulo: 'Sin novedades por ahora',
        detalle: 'Aquí saldrá lo que anuncien las editoriales.',
      );
    }
    final editoriales = {for (final (f, _) in salidas) f.editorial}.toList()
      ..sort();
    final visibles = [
      for (final s in salidas)
        if (_editorial == null || mismaEditorial(s.$1.editorial, _editorial!))
          s,
    ];
    final filas = <Object>[];
    DateTime? semana;
    for (final s in visibles) {
      final suya = _lunes(s.$2.fecha);
      if (suya != semana) filas.add(_semana(semana = suya));
      filas.add(s);
    }
    final t = Theme.of(context);
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final e in [null, ...editoriales])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: ChoiceChip(
                      label: Text(e ?? 'Todas'),
                      showCheckmark: false,
                      selected: _editorial == e,
                      onSelected: (_) => setState(() => _editorial = e),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: filas.length,
            itemBuilder: (context, i) => switch (filas[i]) {
              final String titulo => Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Semantics(
                  header: true,
                  child: Text(
                    titulo,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              (final FichaCatalogo f, final Lanzamiento l) => _fila(f, l),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }

  /// La de su primer tomo y, si no se sabe, la que se encuentre por el título.
  String? _caratula(FichaCatalogo f) =>
      f.portada ??
      _c.series.where(f.es).firstOrNull?.caratula ??
      widget.caratulas?.de(f.titulo);

  Widget _fila(FichaCatalogo f, Lanzamiento l) {
    final mia = _c.series.where(f.es).firstOrNull;
    final tengo = mia?.tengo.contains(l.tomo) ?? false;
    final quiero = mia?.quiero.contains(l.tomo) ?? false;
    final unico = f.total == 1;
    return ListTile(
      key: ValueKey('${f.titulo} ${f.editorial} ${l.tomo}'),
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      leading: Portada(
        titulo: f.titulo,
        cartel: portadaIsbn(l.isbn) ?? _caratula(f),
        respaldo: l.isbn == null ? null : _caratula(f),
        ancho: 42,
      ),
      title: Text(
        unico ? f.titulo : '${f.titulo} ${l.tomo}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        [
          '${f.editorial}, ${diaYMes(l.fecha)}',
          if (l.precio != null) escribirPrecio(l.precio!),
          if (tengo)
            'Lo tienes'
          else if (mia != null && !mia.soloBuscada)
            'La sigues',
        ].join('. '),
      ),
      trailing: tengo
          ? null
          : BotonMarca(
              ayuda: quiero
                  ? 'Dejar de buscar ${f.titulo} ${l.tomo}'
                  : 'Buscar ${f.titulo} ${l.tomo}',
              marcado: quiero,
              icono: Icons.bookmark_add_outlined,
              iconoMarcado: Icons.bookmark_added,
              alPulsar: () => _querer(f, l.tomo),
            ),
      onTap: () => anadirManga(
        context,
        _c,
        MangaEncontrado(
          titulo: f.titulo,
          editorial: f.editorial,
          publicados: f.publicadosA(_c.hoy),
          portadas: f.portadas,
          cartel: mia?.cartel ?? widget.caratulas?.de(f.titulo),
        ),
        total: f.total == null ? null : Future.value(f.total),
      ),
    );
  }
}
