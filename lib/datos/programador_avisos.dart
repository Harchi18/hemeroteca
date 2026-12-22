import 'dart:async';

import '../modelo/fechas.dart';
import 'ajustes.dart';
import 'avisos.dart';
import 'coleccion.dart';

/// Mantiene los avisos del móvil iguales a lo que hay en «Próximos».
class ProgramadorAvisos {
  ProgramadorAvisos(this._coleccion, this._ajustes, this._avisador) {
    _coleccion.addListener(_pronto);
    _ajustes.addListener(_pronto);
  }

  static const hora = 10;

  /// Android limita las alarmas por app; con las más cercanas sobra.
  static const maximo = 50;

  final Coleccion _coleccion;
  final Ajustes _ajustes;
  final Avisador _avisador;
  Timer? _espera;
  String? _ultimos;

  /// Marcar diez tomos seguidos reprograma una vez, no diez.
  void _pronto() {
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 1), programar);
  }

  List<Aviso> avisos() {
    if (!_ajustes.avisos) return const [];
    final ahora = _coleccion.hoy;
    return [
      for (final s in _coleccion.proximas)
        if (DateTime(s.fecha.year, s.fecha.month, s.fecha.day, hora)
            case final cuando when cuando.isAfter(ahora))
          Aviso(
            cuando: cuando,
            titulo: s.titulo,
            texto: s.detalle == 'Estreno'
                ? 'Se estrena hoy'
                : '${s.detalle}: sale hoy',
          ),
    ].take(maximo).toList();
  }

  Future<void> programar() async {
    final lista = avisos();
    final huella = [
      for (final a in lista) '${fechaIso(a.cuando)}|${a.titulo}|${a.texto}',
    ].join('\n');
    if (huella == _ultimos) return;
    try {
      await _avisador.programar(lista);
      _ultimos = huella;
    } catch (_) {
      // Quedarse sin avisos no puede tirar la app. Se reintenta al cambiar algo.
    }
  }

  void dispose() {
    _espera?.cancel();
    _coleccion.removeListener(_pronto);
    _ajustes.removeListener(_pronto);
  }
}
