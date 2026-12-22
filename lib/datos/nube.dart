import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class ErrorNube implements Exception {
  const ErrorNube(this.mensaje);

  /// Listo para enseñarlo en pantalla.
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Dónde se guarda la copia. En las pruebas se cambia por una de mentira.
abstract interface class Nube {
  /// El correo de la sesión, o null si no hay.
  String? get correo;

  /// Avisa cada vez que se entra o se sale.
  Stream<void> get cambios;

  Future<void> pedirEnlace(String correo);
  Future<void> salir();
  Future<void> borrarCuenta();

  /// La copia y su número de revisión, o null si todavía no hay ninguna.
  Future<(Map<String, dynamic>, int)?> leer();

  /// Devuelve false si otro móvil la ha creado antes.
  Future<bool> crear(Map<String, dynamic> datos);

  /// Devuelve false si la copia ya no va por [revision].
  Future<bool> guardar(Map<String, dynamic> datos, int revision);
}

class NubeSupabase implements Nube {
  NubeSupabase._(this._cliente);

  // Datos públicos: van dentro de cualquier app que use Supabase. Lo que
  // protege las copias son las políticas de `supabase/migrations`.
  static const _url = 'https://tgjcjjcyudxkphhjtril.supabase.co';
  static const _clave =
      'sb_publishable_cza46ffQSSFPCyul1x8Skg_xva5l-pH'; // gitleaks:allow

  /// Tiene que coincidir con el AndroidManifest y con el panel de Supabase.
  static const _vuelta = 'io.github.harchi18.hemeroteca://entrar';

  static Future<NubeSupabase> abrir() async {
    final s = await Supabase.initialize(url: _url, publishableKey: _clave);
    return NubeSupabase._(s.client);
  }

  final SupabaseClient _cliente;

  @override
  String? get correo => _cliente.auth.currentUser?.email;

  @override
  Stream<void> get cambios => _cliente.auth.onAuthStateChange
      // Sin red, Supabase reintenta solo: no hay nada que contar.
      .handleError((_) {}, test: (e) => e is AuthRetryableFetchException)
      .handleError(
        (_) => throw const ErrorNube(
          'El enlace no ha funcionado. Pide otro y ábrelo en este móvil',
        ),
      );

  Future<T> _intentar<T>(
    Future<T> Function() accion, {
    String rechazo = 'La sesión ha caducado. Vuelve a entrar',
  }) async {
    try {
      return await accion().timeout(const Duration(seconds: 20));
    } on AuthRetryableFetchException {
      throw const ErrorNube('No hay conexión con la nube');
    } on AuthException catch (e) {
      throw ErrorNube(
        e.statusCode == '429'
            ? 'Has pedido muchos enlaces seguidos. Espera una hora'
            : rechazo,
      );
    } on PostgrestException {
      throw const ErrorNube('La nube ha rechazado la copia');
    } catch (_) {
      throw const ErrorNube('No hay conexión con la nube');
    }
  }

  @override
  Future<void> pedirEnlace(String correo) => _intentar(
    () => _cliente.auth.signInWithOtp(email: correo, emailRedirectTo: _vuelta),
    rechazo: 'No se ha podido enviar el enlace a ese correo',
  );

  @override
  Future<void> salir() =>
      _intentar(() => _cliente.auth.signOut(scope: SignOutScope.local));

  @override
  Future<void> borrarCuenta() async {
    await _intentar(() => _cliente.rpc<void>('borrar_cuenta'));
    try {
      await _cliente.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // La cuenta ya no existe, así que el servidor puede quejarse.
    }
  }

  @override
  Future<(Map<String, dynamic>, int)?> leer() => _intentar(() async {
    final fila = await _cliente
        .from('copias')
        .select('datos, revision')
        .maybeSingle();
    if (fila == null) return null;
    return (fila['datos'] as Map<String, dynamic>, fila['revision'] as int);
  });

  @override
  Future<bool> crear(Map<String, dynamic> datos) => _intentar(() async {
    try {
      await _cliente.from('copias').insert({'datos': datos});
      return true;
    } on PostgrestException catch (e) {
      if (e.code == '23505') return false; // Ya existe.
      rethrow;
    }
  });

  @override
  Future<bool> guardar(Map<String, dynamic> datos, int revision) =>
      _intentar(() async {
        final filas = await _cliente
            .from('copias')
            .update({'datos': datos, 'revision': revision + 1})
            .eq('revision', revision)
            .select('revision');
        return filas.isNotEmpty;
      });
}
