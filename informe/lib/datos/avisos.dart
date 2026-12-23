import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Una salida de la que hay que avisar.
class Aviso {
  const Aviso({
    required this.cuando,
    required this.titulo,
    required this.texto,
  });

  final DateTime cuando;
  final String titulo;
  final String texto;
}

/// Lo que la app necesita del sistema de notificaciones. En las pruebas se
/// cambia por uno de mentira.
abstract interface class Avisador {
  Future<bool> pedirPermiso();
  Future<void> programar(List<Aviso> avisos);
}

class AvisadorAndroid implements Avisador {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _preparado;

  static const _detalles = NotificationDetails(
    android: AndroidNotificationDetails(
      'salidas',
      'Salidas',
      channelDescription: 'El día que sale un tomo o un episodio',
    ),
  );

  Future<void> _preparar() => _preparado ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_aviso'),
    ),
  );

  @override
  Future<bool> pedirPermiso() async {
    await _preparar();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> programar(List<Aviso> avisos) async {
    await _preparar();
    await _plugin.cancelAllPendingNotifications();
    for (final (i, a) in avisos.indexed) {
      await _plugin.zonedSchedule(
        id: i,
        title: a.titulo,
        body: a.texto,
        // Es un instante concreto, así que vale en UTC sin saber la zona.
        scheduledDate: tz.TZDateTime.from(a.cuando, tz.UTC),
        notificationDetails: _detalles,
        // Inexacta: unos minutos dan igual y evita otro permiso.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
