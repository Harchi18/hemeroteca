import 'package:material_ui/material_ui.dart';

import '../datos/nube.dart';
import '../datos/sincronizador.dart';
import '../modelo/fechas.dart';

/// La parte de Ajustes para entrar en la nube y ver cómo va.
class SeccionNube extends StatefulWidget {
  const SeccionNube({super.key, required this.sincronizador});

  final Sincronizador sincronizador;

  @override
  State<SeccionNube> createState() => _SeccionNubeState();
}

class _SeccionNubeState extends State<SeccionNube> {
  final _correo = TextEditingController();
  String? _errorCorreo;
  String? _enviadoA;
  bool _ocupado = false;

  Sincronizador get _s => widget.sincronizador;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _hacer(Future<void> Function() accion) async {
    setState(() => _ocupado = true);
    try {
      await accion();
    } on ErrorNube catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.mensaje)));
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _pedirEnlace() {
    final correo = _correo.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(correo)) {
      setState(() => _errorCorreo = 'Escribe un correo válido');
      return;
    }
    FocusScope.of(context).unfocus();
    _hacer(() async {
      _s.error = null;
      await _s.pedirEnlace(correo);
      if (mounted) setState(() => _enviadoA = correo);
    });
  }

  Future<void> _borrar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar cuenta y copia?'),
        content: const Text(
          'Se borra tu correo y la copia de la nube. Lo que hay en este móvil '
          'no se toca.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar cuenta'),
          ),
        ],
      ),
    );
    if (si == true) await _hacer(_s.borrarCuenta);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _s.correo == null ? _fuera() : _dentro(context, _s.correo!),
    ),
  );

  List<Widget> _fuera() => [
    const Text(
      'Opcional. Guarda tu colección en internet y la mantiene igual en todos '
      'tus móviles. Entras con un enlace que te llega al correo, sin '
      'contraseña.',
    ),
    const SizedBox(height: 12),
    if (_s.error != null) ...[
      Text(
        '${_s.error}.',
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 12),
    ],
    if (_enviadoA != null && _s.error == null) ...[
      Text(
        'Enlace enviado a $_enviadoA. Ábrelo en este móvil.',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      TextButton(
        onPressed: () => setState(() => _enviadoA = null),
        child: const Text('Usar otro correo'),
      ),
    ] else ...[
      TextField(
        controller: _correo,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        onChanged: (_) {
          if (_errorCorreo != null) setState(() => _errorCorreo = null);
        },
        onSubmitted: (_) => _pedirEnlace(),
        decoration: InputDecoration(
          labelText: 'Tu correo',
          errorText: _errorCorreo,
        ),
      ),
      const SizedBox(height: 8),
      FilledButton.tonal(
        onPressed: _ocupado || !_s.disponible ? null : _pedirEnlace,
        child: const Text('Enviarme el enlace'),
      ),
    ],
    const SizedBox(height: 8),
    const Text(
      'Solo se guardan tu correo y tu colección, en un servidor de la Unión '
      'Europea. Puedes borrarlo todo cuando quieras.',
    ),
  ];

  List<Widget> _dentro(BuildContext context, String correo) => [
    Text('Conectado como $correo'),
    const SizedBox(height: 4),
    Text(_estado(), style: const TextStyle(fontWeight: FontWeight.w700)),
    if (_s.cuentaDistinta) ...[
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _ocupado ? null : () => _hacer(_s.juntarConEstaCuenta),
        child: const Text('Juntar con esta cuenta'),
      ),
    ],
    const SizedBox(height: 12),
    Wrap(
      spacing: 8,
      children: [
        FilledButton.tonal(
          onPressed: _ocupado || _s.trabajando ? null : _s.sincronizar,
          child: const Text('Sincronizar ahora'),
        ),
        OutlinedButton(
          onPressed: _ocupado ? null : () => _hacer(_s.salir),
          child: const Text('Cerrar sesión'),
        ),
        TextButton(
          onPressed: _ocupado ? null : _borrar,
          child: const Text('Borrar cuenta y copia'),
        ),
      ],
    ),
  ];

  String _estado() {
    if (_s.cuentaDistinta) {
      return 'Lo que hay en este móvil es de otra cuenta. No se ha subido nada.';
    }
    if (_s.trabajando) return 'Sincronizando…';
    if (_s.error != null) return '${_s.error}. Se reintentará.';
    final u = _s.ultimaVez;
    if (u == null) return 'Sin sincronizar todavía.';
    final minutos = u.minute.toString().padLeft(2, '0');
    return 'Al día. Última vez: ${diaYMes(u)}, ${u.hour}:$minutos.';
  }
}
