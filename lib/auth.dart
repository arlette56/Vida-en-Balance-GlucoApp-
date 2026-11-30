import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'models.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Contrato de autenticación. La app solo depende de esta interfaz.
abstract class AuthRepository {
  /// Usuarios ya cargados (el propio y los clientes que acompaña).
  AppUser? findById(int id);

  Future<AppUser> signIn(String correo, String password);

  /// Recupera la sesión guardada (si la hay).
  Future<AppUser?> restore();

  Future<void> signOut();

  /// Guarda los cambios de perfil, preferencias y rango objetivo.
  Future<void> saveUser(AppUser user);

  /// Vincula a un operador/administrador con otro cliente usando su código.
  /// Devuelve el cliente vinculado.
  Future<AppUser> linkPatient(AppUser user, String linkCode);

  Future<AppUser> register({
    required String nombre,
    required String correo,
    required String password,
    required UserRole role,
    DateTime? fechaNacimiento,
    String sexo = '',
    String objetivo = '',
    String? linkCode,
  });
}

/// Validación de contraseña compartida por la UI y el repositorio.
String? validatePassword(String p) {
  if (p.length < 8) return 'Usa al menos 8 caracteres';
  if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p)) {
    return 'Combina letras y números';
  }
  return null;
}

bool isValidEmail(String e) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

/// Autenticación con Supabase Auth. Los datos de cada cuenta están en la
/// tabla `perfiles` y los clientes que acompaña en `vinculos`.
/// Supabase guarda la sesión en el teléfono, así que no se guarda la
/// contraseña en ningún lado.
class SupabaseAuthRepository implements AuthRepository {
  sb.SupabaseClient get _db => sb.Supabase.instance.client;

  final Map<int, AppUser> _cache = {};
  final _rng = Random.secure();

  @override
  AppUser? findById(int id) => _cache[id];

  @override
  Future<AppUser> signIn(String correo, String password) async {
    try {
      await _db.auth.signInWithPassword(
          email: correo.trim().toLowerCase(), password: password);
    } on sb.AuthException catch (e) {
      throw AuthException(_authMessage(e));
    }
    final u = await _loadCurrent();
    if (u == null) {
      await _db.auth.signOut();
      throw const AuthException(
          'Esta cuenta no tiene perfil. Vuelve a registrarte.');
    }
    return u;
  }

  @override
  Future<AppUser?> restore() async {
    if (_db.auth.currentUser == null) return null;
    return _loadCurrent();
  }

  @override
  Future<void> signOut() async {
    _cache.clear();
    await _db.auth.signOut();
  }

  @override
  Future<AppUser> register({
    required String nombre,
    required String correo,
    required String password,
    required UserRole role,
    DateTime? fechaNacimiento,
    String sexo = '',
    String objetivo = '',
    String? linkCode,
  }) async {
    if (nombre.trim().isEmpty) {
      throw const AuthException('Escribe tu nombre');
    }
    if (!isValidEmail(correo)) {
      throw const AuthException('Escribe un correo válido');
    }
    final pwError = validatePassword(password);
    if (pwError != null) throw AuthException(pwError);

    // Operador y administrador necesitan el código de un cliente.
    final code = (linkCode ?? '').trim().toUpperCase();
    if (!role.isCliente) {
      final ok = await _db.rpc('codigo_valido', params: {'p_codigo': code});
      if (code.isEmpty || ok != true) {
        throw const AuthException(
            'El código de vinculación no es válido. Pídeselo al cliente.');
      }
    }

    // 1) Crear la cuenta en Supabase Auth.
    final sb.AuthResponse res;
    try {
      res = await _db.auth.signUp(
          email: correo.trim().toLowerCase(), password: password);
    } on sb.AuthException catch (e) {
      throw AuthException(_authMessage(e));
    }
    if (res.session == null) {
      throw const AuthException(
          'Falta desactivar «Confirm email» en Supabase (ver la guía).');
    }

    // 2) Crear su perfil (si el código se repite, se intenta con otro).
    for (var intento = 0;; intento++) {
      try {
        await _db.from('perfiles').insert({
          'auth_id': res.user!.id,
          'nombre': nombre.trim(),
          'correo': correo.trim().toLowerCase(),
          'rol': role.name,
          'fecha_nacimiento': _date(fechaNacimiento),
          'sexo': sexo,
          'objetivo': objetivo.trim(),
          'codigo': role.isCliente ? _newLinkCode() : null,
        });
        break;
      } on sb.PostgrestException catch (e) {
        if (e.code != '23505' || intento >= 3) rethrow;
      }
    }

    // 3) Vincular con su primer cliente.
    if (!role.isCliente) {
      await _db.rpc('vincular_cliente', params: {'p_codigo': code});
    }
    return (await _loadCurrent())!;
  }

  @override
  Future<AppUser> linkPatient(AppUser user, String linkCode) async {
    final code = linkCode.trim().toUpperCase();
    final int id;
    try {
      final res =
          await _db.rpc('vincular_cliente', params: {'p_codigo': code});
      id = (res as num).toInt();
    } on sb.PostgrestException catch (e) {
      if (e.message.contains('YA_VINCULADO')) {
        throw const AuthException('Ya acompañas a esa persona');
      }
      throw const AuthException(
          'El código de vinculación no es válido. Pídeselo al cliente.');
    }
    final row = await _db.from('perfiles').select().eq('id', id).single();
    final owner = _fromRow(row);
    _cache[id] = owner;
    user.patientIds.add(id);
    return owner;
  }

  @override
  Future<void> saveUser(AppUser u) async {
    await _db.from('perfiles').update({
      'nombre': u.nombre,
      'fecha_nacimiento': _date(u.fechaNacimiento),
      'sexo': u.sexo,
      'objetivo': u.objetivo,
      'telefono_emergencia': u.telefonoEmergencia,
      'tamano_texto': u.textSize.name,
      'tema': u.theme.name,
      'notificaciones': u.notificaciones,
      'rango_min': u.targetMin,
      'rango_max': u.targetMax,
    }).eq('id', u.id);
  }

  // ───────── Ayudantes ─────────

  /// Carga el perfil de quien inició sesión y los de sus clientes.
  Future<AppUser?> _loadCurrent() async {
    final authId = _db.auth.currentUser?.id;
    if (authId == null) return null;
    final row =
        await _db.from('perfiles').select().eq('auth_id', authId).maybeSingle();
    if (row == null) return null;

    final links = await _db
        .from('vinculos')
        .select('cliente_id')
        .eq('acompanante_id', row['id']);
    final ids = [for (final l in links) (l['cliente_id'] as num).toInt()];

    _cache.clear();
    final user = _fromRow(row, patientIds: ids);
    _cache[user.id] = user;
    if (ids.isNotEmpty) {
      final rows = await _db.from('perfiles').select().inFilter('id', ids);
      for (final r in rows) {
        final p = _fromRow(r);
        _cache[p.id] = p;
      }
    }
    return user;
  }

  AppUser _fromRow(Map<String, dynamic> r, {List<int>? patientIds}) {
    final birth = r['fecha_nacimiento'] as String?;
    return AppUser(
      id: (r['id'] as num).toInt(),
      nombre: r['nombre'] as String,
      correo: r['correo'] as String,
      role: UserRole.values.byName(r['rol'] as String),
      fechaNacimiento: birth == null ? null : DateTime.parse(birth),
      sexo: r['sexo'] as String? ?? '',
      objetivo: r['objetivo'] as String? ?? '',
      telefonoEmergencia: r['telefono_emergencia'] as String? ?? '',
      linkCode: r['codigo'] as String?,
      patientIds: patientIds,
      textSize: TextSizeOption.values.byName(r['tamano_texto'] as String),
      theme: ThemeOption.values.byName(r['tema'] as String),
      notificaciones: r['notificaciones'] as bool,
      targetMin: r['rango_min'] as int,
      targetMax: r['rango_max'] as int,
    );
  }

  String? _date(DateTime? d) => d == null
      ? null
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _authMessage(sb.AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Correo o contraseña incorrectos';
    if (m.contains('already registered')) {
      return 'Ya existe una cuenta con ese correo';
    }
    if (m.contains('not confirmed')) {
      return 'Confirma tu correo antes de iniciar sesión';
    }
    // Problemas de internet: mensaje claro, sin códigos técnicos.
    if (e is sb.AuthRetryableFetchException ||
        m.contains('socket') ||
        m.contains('clientexception') ||
        m.contains('failed host lookup') ||
        m.contains('connection')) {
      return 'No hay conexión a internet. Revisa tu Wi-Fi o tus datos e intenta de nuevo.';
    }
    return 'No se pudo completar. Intenta de nuevo en un momento.';
  }

  String _newLinkCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // sin 0/O/1/I
    return 'VIDA-${List.generate(5, (_) => chars[_rng.nextInt(chars.length)]).join()}';
  }
}
