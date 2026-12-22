import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelo/fechas.dart';

/// Preferencias de este móvil. No van en la copia de seguridad: así la clave
/// de TMDB no acaba pegada en un chat.
class Ajustes extends ChangeNotifier {
  Ajustes(this._prefs);

  final SharedPreferences _prefs;

  String get claveTmdb => _prefs.getString('claveTmdb') ?? '';
  bool get avisos => _prefs.getBool('avisos') ?? false;

  DateTime? get ultimaCopia =>
      DateTime.tryParse(_prefs.getString('ultimaCopia') ?? '');

  Future<void> apuntarCopia(DateTime cuando) async {
    await _prefs.setString('ultimaCopia', fechaIso(cuando));
    notifyListeners();
  }

  Future<void> ponerClaveTmdb(String clave) async {
    await _prefs.setString('claveTmdb', clave.trim());
    notifyListeners();
  }

  Future<void> ponerAvisos(bool si) async {
    await _prefs.setBool('avisos', si);
    notifyListeners();
  }
}
