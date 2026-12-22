import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../datos/tmdb.dart';
import '../modelo/anime.dart';
import '../tema.dart';
import 'editar_anime.dart';

class MisAnimes extends StatefulWidget {
  const MisAnimes({super.key, required this.coleccion, required this.ajustes});

  final Coleccion coleccion;
  final Ajustes ajustes;

  @override
  State<MisAnimes> createState() => _MisAnimesState();
}

class _MisAnimesState extends State<MisAnimes> {
  EstadoAnime? _estado;
  TipoAnime? _tipo;

  @override
  Widget build(BuildContext context) {
    final todos = widget.coleccion.animes;
    if (todos.isEmpty) {
      return const Vacio(
        titulo: 'Ningún anime todavía',
        detalle: 'Añade las series y pelis que has visto o quieres ver.',
      );
    }
    final deTipo = [
      for (final a in todos)
        if (_tipo == null || a.tipo == _tipo) a,
    ];
    final visibles = [
      for (final a in deTipo)
        if (_estado == null || a.estado == _estado) a,
    ];
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              spacing: 8,
              children: [
                for (final t in TipoAnime.values)
                  FilterChip(
                    label: Text(t == TipoAnime.serie ? 'Series' : 'Pelis'),
                    selected: _tipo == t,
                    onSelected: (si) => setState(() => _tipo = si ? t : null),
                  ),
                const SizedBox(height: 24, child: VerticalDivider(width: 8)),
                for (final e in EstadoAnime.values)
                  FilterChip(
                    label: Text(
                      '${e.nombre} ${deTipo.where((a) => a.estado == e).length}',
                    ),
                    selected: _estado == e,
                    onSelected: (si) => setState(() => _estado = si ? e : null),
                  ),
              ],
            ),
          ),
        ),
        if (visibles.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Vacio(
              titulo: 'Nada con estos filtros',
              detalle: 'Quita alguno para ver el resto.',
              accion: OutlinedButton(
                onPressed: () => setState(() => _estado = _tipo = null),
                child: const Text('Quitar filtros'),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 96),
            sliver: SliverList.builder(
              itemCount: visibles.length,
              itemBuilder: (_, i) =>
                  _Fila(anime: visibles[i], coleccion: widget.coleccion),
            ),
          ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.anime, required this.coleccion});

  final Anime anime;
  final Coleccion coleccion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.colorScheme.onSurfaceVariant;
    final a = anime;
    final quedan = a.episodios == null || a.vistos < a.episodios!;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EditarAnime(coleccion: coleccion, anime: a),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Cartel(anime: a, ancho: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.titulo,
                    style: t.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      a.tipo.nombre,
                      if (a.anio != null) '${a.anio}',
                      a.estado.nombre.toLowerCase(),
                      if (a.nota != null) '${a.nota}/10',
                    ].join(', '),
                    style: t.textTheme.bodyMedium?.copyWith(color: gris),
                  ),
                  if (a.tipo == TipoAnime.serie &&
                      a.estado != EstadoAnime.vista &&
                      a.vistos > 0)
                    _Progreso(anime: a),
                ],
              ),
            ),
            if (a.tipo == TipoAnime.serie &&
                a.estado == EstadoAnime.viendo &&
                quedan)
              IconButton(
                tooltip: 'He visto el episodio ${a.vistos + 1}',
                icon: const Icon(Icons.exposure_plus_1),
                onPressed: () =>
                    coleccion.ponerAnime(a.conUnoMas(coleccion.hoy)),
              )
            else if (a.tipo == TipoAnime.peli && a.estado != EstadoAnime.vista)
              IconButton(
                tooltip: 'Marcar como vista',
                icon: const Icon(Icons.check_circle_outline),
                onPressed: () =>
                    coleccion.ponerAnime(a.conEstado(EstadoAnime.vista)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Progreso extends StatelessWidget {
  const _Progreso({required this.anime});

  final Anime anime;

  @override
  Widget build(BuildContext context) {
    final total = anime.episodios;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          if (total != null && total > 0)
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: (anime.vistos / total).clamp(0, 1).toDouble(),
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          Text(
            total == null
                ? 'Visto hasta el ${anime.vistos}'
                : '${anime.vistos} de $total episodios',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// El cartel de TMDB o, si no hay (o no hay red), un papel con la inicial.
class Cartel extends StatelessWidget {
  const Cartel({super.key, required this.anime, required this.ancho});

  final Anime anime;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final papel = ColoredBox(
      color: papelDe(anime.titulo),
      child: Center(
        child: Text(
          anime.titulo.isEmpty
              ? ''
              : anime.titulo.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: tinta,
            fontSize: ancho * 0.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
    final ruta = anime.cartel;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: ancho,
          height: ancho * 1.5,
          child: ruta == null
              ? papel
              : Image.network(
                  Tmdb.urlCartel(ruta),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => papel,
                  loadingBuilder: (_, imagen, carga) =>
                      carga == null ? imagen : papel,
                ),
        ),
      ),
    );
  }
}
