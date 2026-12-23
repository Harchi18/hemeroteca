import 'package:material_ui/material_ui.dart';

/// Una pantalla con subpestañas arriba.
class ConPestanas extends StatelessWidget {
  const ConPestanas({super.key, required this.pestanas, this.alCambiar});

  final List<(String, Widget)> pestanas;
  final ValueChanged<int>? alCambiar;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: pestanas.length,
    child: _Vigila(
      alCambiar: alCambiar,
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
    ),
  );
}

/// Avisa de la pestaña en la que se está, también al deslizar con el dedo.
class _Vigila extends StatefulWidget {
  const _Vigila({required this.alCambiar, required this.child});

  final ValueChanged<int>? alCambiar;
  final Widget child;

  @override
  State<_Vigila> createState() => _VigilaState();
}

class _VigilaState extends State<_Vigila> {
  TabController? _control;
  int _ultima = 0;

  void _mirar() {
    final i = _control!.index;
    if (i == _ultima) return;
    _ultima = i;
    widget.alCambiar?.call(i);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _control?.removeListener(_mirar);
    _control = DefaultTabController.of(context)..addListener(_mirar);
  }

  @override
  void dispose() {
    _control?.removeListener(_mirar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
