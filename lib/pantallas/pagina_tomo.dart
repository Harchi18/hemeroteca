import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/coleccion.dart';
import '../datos/fotos.dart';
import '../modelo/fechas.dart';
import '../modelo/ficha_tomo.dart';
import '../modelo/serie.dart';
import '../tema.dart';
import 'efectos.dart';
import 'portada.dart';

/// Hace una foto y la pone como portada de un tomo.
Future<void> fotografiar(
  BuildContext context,
  Coleccion coleccion,
  String id,
  int tomo,
) async {
  final antes = coleccion.porId(id)?.fichas[tomo]?.portada;
  final String? foto;
  try {
    foto = await Fotos.hacer();
  } catch (_) {
    if (context.mounted) avisar(context, 'No he podido abrir la cámara');
    return;
  }
  if (foto == null) return;
  await coleccion.cambiarFicha(id, tomo, (f) => f.copia(portada: () => foto));
  // Si la serie usaba la vieja como carátula, hay que conservarla.
  if (coleccion.porId(id)?.cartel != antes) Fotos.borrar(antes);
}

/// Todo lo de un tomo: su portada, si lo tienes, si lo has leído, lo que
/// costó… Se guarda según se cambia, sin botón.
class PaginaTomo extends StatefulWidget {
  const PaginaTomo({
    super.key,
    required this.coleccion,
    required this.id,
    required this.tomo,
  });

  final Coleccion coleccion;
  final String id;
  final int tomo;

  @override
  State<PaginaTomo> createState() => _PaginaTomoState();
}

class _PaginaTomoState extends State<PaginaTomo> {
  Coleccion get _c => widget.coleccion;
  int get _n => widget.tomo;

  late final _precio = TextEditingController();
  late final _comentario = TextEditingController();
  late final _sitio = TextEditingController();
  String? _errorPrecio;

  @override
  void initState() {
    super.initState();
    final s = _c.porId(widget.id);
    final f = s?.fichas[_n];
    _precio.text = f?.precio == null
        ? ''
        : escribirPrecio(f!.precio!).replaceAll(' €', '');
    _comentario.text = f?.comentario ?? '';
    _sitio.text = s?.sitio ?? '';
  }

  @override
  void dispose() {
    for (final c in [_precio, _comentario, _sitio]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cambiar(FichaTomo Function(FichaTomo) cambio) =>
      _c.cambiarFicha(widget.id, _n, cambio);

  void _escribirPrecio(String texto) {
    final precio = leerPrecio(texto);
    final vacio = texto.trim().isEmpty;
    setState(
      () => _errorPrecio = precio == null && !vacio
          ? 'Escríbelo así: 9,95'
          : null,
    );
    if (precio != null || vacio) _cambiar((f) => f.copia(precio: () => precio));
  }

  void _tener(Serie s, bool si) {
    _c.marcar(s.id, _n, tengo: si, comprado: si);
    if (!si) {
      avisar(
        context,
        'Quitado el $_n',
        deshacer: () => _c.restaurarTomo(s, _n),
      );
    } else if (!s.completa && (_c.porId(s.id)?.completa ?? false)) {
      celebrar(context, lema: '¡COMPLETA!', titulo: s.titulo, cartel: s.caratula);
    }
  }

  Future<void> _elegirDia(
    String ayuda,
    DateTime? actual,
    FichaTomo Function(FichaTomo, DateTime?) poner,
  ) async {
    final hoy = soloDia(_c.hoy);
    final dia = await showDatePicker(
      context: context,
      helpText: ayuda,
      initialDate: actual ?? hoy,
      firstDate: DateTime(1980),
      lastDate: hoy,
    );
    if (dia != null) await _cambiar((f) => poner(f, dia));
  }

  Future<void> _portada(Serie s, String? portada) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (hoja) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Hacer una foto'),
            subtitle: const Text(
              'Se recorta y endereza sola. Se queda en este móvil.',
            ),
            onTap: () {
              Navigator.pop(hoja);
              fotografiar(context, _c, s.id, _n);
            },
          ),
          if (portada != null) ...[
            ListTile(
              leading: const Icon(Icons.collections_bookmark_outlined),
              title: const Text('Usarla también para la serie'),
              onTap: () {
                Navigator.pop(hoja);
                _c.ponerCaratula(
                  s.id,
                  portada,
                  s.mangaUpdatesId,
                  mia: true,
                );
              },
            ),
            if (s.fichas[_n]?.portada != null)
              ListTile(
                leading: const Icon(Icons.hide_image_outlined),
                title: const Text('Quitar mi foto'),
                onTap: () {
                  Navigator.pop(hoja);
                  _cambiar((f) => f.copia(portada: () => null));
                },
              ),
          ],
        ],
      ),
    ),
  );

  void _ir(int tomo) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => PaginaTomo(coleccion: _c, id: widget.id, tomo: tomo),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) {
      final s = _c.porId(widget.id);
      if (s == null) return const Scaffold();
      final f = s.fichas[_n] ?? const FichaTomo();
      final portada = s.portadaDe(_n);
      final tengo = s.tengo.contains(_n);
      final leido = s.leidos.contains(_n);
      final salida = s.lanzamientoDe(_n);
      final sugerido = s.precioDe(_n);
      final t = Theme.of(context).textTheme;
      final gris = Theme.of(context).colorScheme.onSurfaceVariant;
      final negrita = t.titleSmall?.copyWith(fontWeight: FontWeight.w800);
      return PaginaConFondo(
        cartel: portada ?? s.caratula,
        acciones: const [],
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: portada == null ? 'Poner portada' : 'Cambiar portada',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _portada(s, portada),
                  child: SelloAlMarcar(
                    marcado: tengo,
                    child: Stack(
                      children: [
                        Portada(
                          titulo: s.titulo,
                          cartel: portada,
                          texto: '$_n',
                          ancho: 132,
                          vuelo: 'tomo-${s.id}-$_n',
                        ),
                        if (portada == null)
                          const Positioned(
                            right: 6,
                            bottom: 6,
                            child: CircleAvatar(
                              radius: 17,
                              backgroundColor: tinta,
                              foregroundColor: Colors.white,
                              child: Icon(Icons.photo_camera, size: 18),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        s.total == 1 ? s.titulo : '${s.titulo} $_n',
                        style: const TextStyle(
                          fontFamily: letraRotulo,
                          fontSize: 20,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (s.editorial.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          s.editorial,
                          style: t.bodyLarge?.copyWith(color: gris),
                        ),
                      ),
                    if (salida != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '${salida.haSalido(_c.hoy) ? 'Salió' : 'Sale'} el '
                          '${diaYMes(salida.fecha)} de ${salida.fecha.year}',
                          style: t.bodyMedium?.copyWith(color: gris),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilterChip(
                label: const Text('Lo tengo'),
                selected: tengo,
                onSelected: (si) => _tener(s, si),
              ),
              FilterChip(
                label: const Text('Leído'),
                selected: leido,
                onSelected: (si) {
                  HapticFeedback.selectionClick();
                  _c.marcarLeido(s.id, _n, leido: si, hoyMismo: true);
                },
              ),
              if (!tengo)
                FilterChip(
                  label: const Text('Lo busco'),
                  selected: s.quiero.contains(_n),
                  onSelected: (si) => _c.querer(s.id, _n, quiero: si),
                ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _precio,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: _escribirPrecio,
            decoration: InputDecoration(
              labelText: 'Precio',
              suffixText: '€',
              errorText: _errorPrecio,
              helperText: f.precio == null && sugerido != null
                  ? 'Si no lo pones, cuenta ${escribirPrecio(sugerido)}'
                  : null,
            ),
          ),
          if (f.precio != null && f.precio != s.precio)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _c.cambiarPrecio(s.id, f.precio),
                child: Text(
                  'Usar ${escribirPrecio(f.precio!)} en toda la serie',
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            f.nota == null ? 'Tu nota: sin poner' : 'Tu nota: ${f.nota}',
            style: negrita,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 1; i <= 10; i++)
                ChoiceChip(
                  label: Text('$i'),
                  showCheckmark: false,
                  selected: f.nota == i,
                  onSelected: (si) =>
                      _cambiar((f) => f.copia(nota: () => si ? i : null)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (tengo)
            _Dia(
              icono: Icons.shopping_bag_outlined,
              titulo: 'Comprado',
              dia: f.comprado,
              alTocar: () => _elegirDia(
                'Cuándo lo compraste',
                f.comprado,
                (f, d) => f.copia(comprado: () => d),
              ),
              alQuitar: () => _cambiar((f) => f.copia(comprado: () => null)),
            ),
          if (leido)
            _Dia(
              icono: Icons.menu_book_outlined,
              titulo: 'Leído',
              dia: f.leido,
              alTocar: () => _elegirDia(
                'Cuándo lo leíste',
                f.leido,
                (f, d) => f.copia(leido: () => d),
              ),
              alQuitar: () => _cambiar((f) => f.copia(leido: () => null)),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _sitio,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (v) => _c.cambiarSitio(s.id, v.trim()),
            decoration: const InputDecoration(
              labelText: 'Dónde guardas la serie',
              hintText: 'Balda de arriba',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _comentario,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (v) => _cambiar((f) => f.copia(comentario: v.trim())),
            decoration: const InputDecoration(labelText: 'Comentario'),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_n > 1)
                TextButton.icon(
                  onPressed: () => _ir(_n - 1),
                  icon: const Icon(Icons.chevron_left),
                  label: Text('Tomo ${_n - 1}'),
                )
              else
                const SizedBox.shrink(),
              if (_n < s.tomosVisibles)
                TextButton.icon(
                  onPressed: () => _ir(_n + 1),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right),
                  label: Text('Tomo ${_n + 1}'),
                ),
            ],
          ),
        ],
      );
    },
  );
}

class _Dia extends StatelessWidget {
  const _Dia({
    required this.icono,
    required this.titulo,
    required this.dia,
    required this.alTocar,
    required this.alQuitar,
  });

  final IconData icono;
  final String titulo;
  final DateTime? dia;
  final VoidCallback alTocar;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icono),
    title: Text(titulo),
    subtitle: Text(
      dia == null ? 'Sin fecha' : 'El ${diaYMes(dia!)} de ${dia!.year}',
    ),
    trailing: dia == null
        ? null
        : IconButton(
            tooltip: 'Quitar fecha',
            icon: const Icon(Icons.close),
            onPressed: alQuitar,
          ),
    onTap: alTocar,
  );
}
