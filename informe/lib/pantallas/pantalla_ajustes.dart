import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/sincronizador.dart';
import '../modelo/fechas.dart';
import '../tema.dart';
import 'seccion_nube.dart';

class PantallaAjustes extends StatefulWidget {
  const PantallaAjustes({
    super.key,
    required this.coleccion,
    required this.ajustes,
    required this.sincronizador,
  });

  final Coleccion coleccion;
  final Ajustes ajustes;
  final Sincronizador sincronizador;

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  static const _logoTmdb =
      'https://www.themoviedb.org/assets/v4/logos/v2/blue_short-8e7b30f73a4020692ccca9c88bafe5dcb6f8a62a4c6bc55cd9ba82bb2cd95f6c.svg';

  late final _clave = TextEditingController(text: widget.ajustes.claveTmdb);
  bool _verClave = false;

  @override
  void dispose() {
    _clave.dispose();
    super.dispose();
  }

  void _avisar(String texto) => avisar(context, texto);

  Future<void> _guardarClave() async {
    FocusScope.of(context).unfocus();
    await widget.ajustes.ponerClaveTmdb(_clave.text);
    if (mounted) {
      _avisar(_clave.text.trim().isEmpty ? 'Clave quitada' : 'Clave guardada');
    }
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.coleccion.exportar()));
    await widget.ajustes.apuntarCopia(widget.coleccion.hoy);
    if (mounted) _avisar('Copiada. Pégala en una nota o en un correo para ti.');
  }

  Future<void> _restaurar() async {
    final texto = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoRestaurar(),
    );
    if (texto == null || !mounted) return;
    try {
      final c = widget.coleccion;
      final (series, animes) = c.revisarCopia(texto);
      final conNube = widget.sincronizador.correo != null;
      final sustituir = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('¿Qué hago con la copia?'),
          content: Text(
            'En la copia: manga $series, anime $animes.\n'
            'Ahora tienes: manga ${c.numeroDeSeries}, anime '
            '${c.numeroDeAnimes}.\n\n'
            'Juntar añade lo de la copia sin borrar nada. Sustituir quita lo '
            'que no esté en ella'
            '${conNube ? ', también en la nube y en tus otros móviles' : ''}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sustituir'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Juntar'),
            ),
          ],
        ),
      );
      if (sustituir == null) return;
      await (sustituir ? c.importar(texto) : c.juntar(texto));
      if (mounted) _avisar('Copia restaurada');
    } on FormatException catch (e) {
      if (mounted) _avisar('${e.message}. No se ha cambiado nada.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final titulo = t.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text('Copia en la nube', style: titulo),
            const SizedBox(height: 4),
            SeccionNube(sincronizador: widget.sincronizador),
            const SizedBox(height: 32),
            Text('Copia a mano', style: titulo),
            const SizedBox(height: 4),
            const Text(
              'Copia todo como texto, para pegarlo en una nota o en otro móvil.',
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: widget.ajustes,
              builder: (_, _) => Text(
                widget.ajustes.ultimaCopia == null
                    ? 'Todavía no has hecho ninguna.'
                    : 'Última copia: ${diaYMes(widget.ajustes.ultimaCopia!)} de '
                          '${widget.ajustes.ultimaCopia!.year}.',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _copiar,
                  child: const Text('Hacer copia'),
                ),
                OutlinedButton(
                  onPressed: _restaurar,
                  child: const Text('Restaurar copia'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text('Anime con TMDB', style: titulo),
            const SizedBox(height: 4),
            const Text(
              'Opcional: el buscador ya funciona sin esto. Con una clave gratis '
              'de themoviedb.org (Ajustes > API) verás más títulos en español. '
              'Se queda en este móvil.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _clave,
              obscureText: !_verClave,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => _guardarClave(),
              decoration: InputDecoration(
                labelText: 'Clave de TMDB',
                suffixIcon: IconButton(
                  tooltip: _verClave ? 'Ocultar clave' : 'Ver clave',
                  icon: Icon(
                    _verClave ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _verClave = !_verClave),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: _guardarClave,
                child: const Text('Guardar clave'),
              ),
            ),
            const SizedBox(height: 32),
            Text('Créditos', style: titulo),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              // El color va aquí: el dibujo trae sus estilos en un formato que
              // la librería no entiende y saldría en negro.
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: const LinearGradient(
                  colors: [Color(0xFF90CEA1), Color(0xFF01B4E4)],
                ).createShader,
                child: SvgPicture.network(
                  _logoTmdb,
                  height: 22,
                  semanticsLabel: 'TMDB',
                  placeholderBuilder: (_) => const Text('TMDB'),
                  errorBuilder: (_, _, _) => const Text('TMDB'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Datos y carteles de anime de TMDB. This product uses the TMDB API '
              'but is not endorsed or certified by TMDB.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Series de manga de MangaUpdates. Portadas españolas de Casa del '
              'Libro. Códigos de barras de la Biblioteca Nacional de España. '
              'Anime de Kitsu. Títulos en español de Wikidata.',
            ),
            Wrap(
              children: [
                for (final (nombre, sitio) in const [
                  ('MangaUpdates', 'www.mangaupdates.com'),
                  ('Casa del Libro', 'www.casadellibro.com'),
                  ('Biblioteca Nacional', 'www.bne.es'),
                  ('Kitsu', 'kitsu.app'),
                  ('Wikidata', 'www.wikidata.org'),
                ])
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.https(sitio),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text(nombre),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Las fechas de los tomos salen de los anuncios de las editoriales.',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Hemeroteca',
                ),
                child: const Text('Licencias'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogoRestaurar extends StatefulWidget {
  const _DialogoRestaurar();

  @override
  State<_DialogoRestaurar> createState() => _DialogoRestaurarState();
}

class _DialogoRestaurarState extends State<_DialogoRestaurar> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Restaurar copia'),
    content: TextField(
      controller: _campo,
      maxLines: 5,
      decoration: const InputDecoration(hintText: 'Pega aquí la copia'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _campo.text),
        child: const Text('Revisar'),
      ),
    ],
  );
}
