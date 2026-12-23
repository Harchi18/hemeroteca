import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/ajustes.dart';
import '../datos/coleccion.dart';
import '../modelo/anime.dart';
import '../tema.dart';
import 'editar_anime.dart';
import 'efectos.dart';
import 'portada.dart';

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
        detalle: 'Busca las series y pelis que has visto o quieres ver.',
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

  void _unoMas(BuildContext context) {
    HapticFeedback.selectionClick();
    final nuevo = anime.conUnoMas(coleccion.hoy);
    if (nuevo.estado == EstadoAnime.vista) {
      return _acabar(context);
    }
    coleccion.cambiarAnime(anime.id, (a) => a.conUnoMas(coleccion.hoy));
  }

  void _acabar(BuildContext context) {
    final antes = anime;
    celebrar(
      context,
      lema: '¡TERMINADA!',
      titulo: antes.titulo,
      cartel: antes.cartel,
    );
    avisar(
      context,
      '${antes.titulo}, vista',
      deshacer: () => coleccion.desmarcarAnime(antes),
    );
    coleccion.cambiarAnime(
      antes.id,
      (a) => a.conEstado(EstadoAnime.vista),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.colorScheme.onSurfaceVariant;
    final a = anime;
    final quedan = a.episodios == null || a.vistos < a.episodios!;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EditarAnime(
            coleccion: coleccion,
            anime: a,
            vuelo: 'anime-${a.id}',
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Portada(
              titulo: a.titulo,
              cartel: a.cartel,
              ancho: 60,
              vuelo: 'anime-${a.id}',
            ),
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
                      if (a.temporadas.length > 1)
                        '${a.temporadas.length} temporadas',
                      a.estado.nombre.toLowerCase(),
                      if (a.nota != null) '${a.nota}/10',
                    ].join(', '),
                    style: t.textTheme.bodyMedium?.copyWith(color: gris),
                  ),
                  if (a.tipo == TipoAnime.serie &&
                      (a.estado != EstadoAnime.vista || a.nuevos > 0) &&
                      a.vistos > 0)
                    _Progreso(anime: a),
                ],
              ),
            ),
            if (a.tipo == TipoAnime.serie &&
                (a.estado == EstadoAnime.viendo && quedan || a.nuevos > 0))
              IconButton(
                tooltip: a.temporadas.length < 2
                    ? 'He visto el episodio ${a.vistos + 1}'
                    : 'He visto ${a.episodio(a.vistos + 1)}',
                icon: const Icon(Icons.exposure_plus_1),
                onPressed: () => _unoMas(context),
              )
            else if (a.tipo == TipoAnime.peli && a.estado != EstadoAnime.vista)
              IconButton(
                tooltip: 'Marcar como vista',
                icon: const Icon(Icons.check_circle_outline),
                onPressed: () => _acabar(context),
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
              child: TweenAnimationBuilder(
                tween: Tween<double>(
                  end: (anime.vistos / total).clamp(0, 1).toDouble(),
                ),
                duration: Duration(
                  milliseconds: sinMovimiento(context) ? 0 : 420,
                ),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          Text(
            anime.nuevos > 0
                ? '${anime.nuevos} sin ver'
                : anime.temporadas.length > 1
                ? 'Vas por ${anime.episodio(anime.vistos)}'
                : total == null
                ? 'Visto hasta el ${anime.vistos}'
                : '${anime.vistos} de $total episodios',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
