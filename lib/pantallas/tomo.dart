import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Un tomo de la cuadrícula: relleno si lo tienes, hueco si te falta.
class Tomo extends StatelessWidget {
  const Tomo({
    super.key,
    required this.numero,
    required this.titulo,
    required this.tengo,
    this.leido = false,
    required this.alTocar,
    this.alMantener,
  });

  final int numero;

  /// El de la serie, que decide el color.
  final String titulo;
  final bool tengo;
  final bool leido;
  final VoidCallback alTocar;
  final VoidCallback? alMantener;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label:
          'Tomo $numero, ${tengo ? 'lo tienes' : 'te falta'}'
          '${leido ? ', leído' : ''}',
      excludeSemantics: true,
      onTap: alTocar,
      onLongPress: alMantener,
      child: Material(
        color: tengo ? papelDe(titulo) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: tengo ? BorderSide.none : BorderSide(color: esquema.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alTocar,
          onLongPress: alMantener,
          child: SizedBox(
            width: 52,
            height: 68,
            child: Stack(
              children: [
                Center(
                  // Con la letra muy grande, «100» se partiría en dos líneas y
                  // se leería otro tomo.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$numero',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: tengo ? FontWeight.w900 : FontWeight.w400,
                        color: tengo ? tinta : esquema.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (leido)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Icon(
                      Icons.done_all,
                      size: 16,
                      color: tengo ? tinta : esquema.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
