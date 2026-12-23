import 'package:material_ui/material_ui.dart';

/// Una pantalla con subpestañas arriba.
class ConPestanas extends StatelessWidget {
  const ConPestanas({super.key, required this.pestanas});

  final List<(String, Widget)> pestanas;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: pestanas.length,
    child: Column(
      children: [
        TabBar(
          labelStyle: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
          tabs: [
            for (final (nombre, _) in pestanas)
              // Con la letra muy grande, antes encoger que cortar.
              Tab(
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(nombre)),
              ),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [for (final (_, pantalla) in pestanas) pantalla],
          ),
        ),
      ],
    ),
  );
}
