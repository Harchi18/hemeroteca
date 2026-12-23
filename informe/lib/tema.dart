import 'package:material_ui/material_ui.dart';

import 'modelo/serie.dart';

/// Las revistas de manga se imprimen en papel barato teñido por secciones.
/// Cada serie lleva siempre el mismo papel, y eso ayuda a encontrarla.
const _papeles = [
  Color(0xFFF2B8C1),
  Color(0xFFA9D3E6),
  Color(0xFFB9DDB1),
  Color(0xFFF1D77A),
  Color(0xFFD0BEE8),
  Color(0xFFF3BE94),
];

const tinta = Color(0xFF17171C);
const bermellon = Color(0xFFD8321F);

/// Para títulos y números: gruesa y ancha, como los rótulos de las portadas.
const letraRotulo = 'Rotulo';

Color papelDe(String titulo) =>
    _papeles[titulo.codeUnits.fold(0, (a, b) => a + b) % _papeles.length];

ThemeData tema(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  final fondo = oscuro ? const Color(0xFF121216) : const Color(0xFFFAFAFB);
  final texto = oscuro ? const Color(0xFFF1F1F4) : tinta;
  final esquema = ColorScheme.fromSeed(seedColor: bermellon, brightness: brillo)
      .copyWith(
        primary: oscuro ? const Color(0xFFFF8A75) : bermellon,
        onPrimary: oscuro ? tinta : Colors.white,
        surface: fondo,
        onSurface: texto,
        onSurfaceVariant: oscuro
            ? const Color(0xFFB5B5C0)
            : const Color(0xFF5B5B66),
        outline: oscuro ? const Color(0xFF6E6E7A) : const Color(0xFF8A8A96),
        surfaceContainer: oscuro ? const Color(0xFF1C1C22) : Colors.white,
      );
  final base = ThemeData(
    colorScheme: esquema,
    scaffoldBackgroundColor: fondo,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: fondo,
      foregroundColor: texto,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: letraRotulo,
        fontSize: 22,
        color: texto,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}

/// Un aviso abajo. Con [deshacer] dura más: en la tienda, con las manos
/// ocupadas, cuatro segundos no dan tiempo.
void avisar(BuildContext context, String texto, {VoidCallback? deshacer}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: Duration(seconds: deshacer == null ? 4 : 8),
          content: Text(texto),
          action: deshacer == null
              ? null
              : SnackBarAction(label: 'Deshacer', onPressed: deshacer),
        ),
      );

/// «6 tomos», «5 de 14» o «14 de 14, completa».
String cuantosTomos(Serie s) => [
  if (s.total == null)
    '${s.tengo.length} ${s.tengo.length == 1 ? 'tomo' : 'tomos'}'
  else
    '${s.tengo.length} de ${s.total}',
  if (s.completa) 'completa',
].join(', ');

/// Texto centrado para cuando una pantalla no tiene nada que enseñar.
class Vacio extends StatelessWidget {
  const Vacio({
    super.key,
    required this.titulo,
    required this.detalle,
    this.accion,
  });

  final String titulo;
  final String detalle;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: t.textTheme.titleMedium?.copyWith(
                fontFamily: letraRotulo,
                fontSize: 19,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              detalle,
              textAlign: TextAlign.center,
              style: t.textTheme.bodyLarge?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            if (accion != null) ...[const SizedBox(height: 20), accion!],
          ],
        ),
      ),
    );
  }
}
