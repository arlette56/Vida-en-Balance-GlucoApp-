# Cambios Vida en Balance: mensajes de error claros, boton de emergencia
# y el cliente puede registrar lo que comio.
# Ejecutar desde la carpeta del proyecto (donde esta pubspec.yaml):
#   powershell -ExecutionPolicy Bypass -File .\cambios_vida_en_balance.ps1

$ErrorActionPreference = 'Stop'
if (-not (Test-Path (Join-Path $PWD 'pubspec.yaml'))) {
  Write-Host 'Abre la terminal en la carpeta donde esta pubspec.yaml' -ForegroundColor Red
  exit 1
}
$utf8 = New-Object System.Text.UTF8Encoding $false
$respaldo = Join-Path (Split-Path $PWD -Parent) ('respaldo_vida_en_balance_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
Write-Host "Respaldo de tus archivos originales en: $respaldo" -ForegroundColor Cyan

function Escribir([string]$ruta, [string]$contenido) {
  $full = Join-Path $PWD $ruta
  if (Test-Path $full) {
    $dest = Join-Path $respaldo $ruta
    New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
    Copy-Item $full $dest
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [IO.File]::WriteAllText($full, $contenido.Replace("`r`n", "`n") + "`n", $utf8)
  Write-Host "  OK  $ruta" -ForegroundColor Green
}

Escribir 'lib\models.dart' @'
import 'package:flutter/material.dart';

import 'format.dart';

// ───────────── Glucosa (RegistroGlucosa) ─────────────

enum GlucoseMoment {
  ayunas('En ayunas', Icons.wb_twilight),
  despuesDeComer('Después de comer', Icons.restaurant),
  antesDeDormir('Antes de dormir', Icons.nightlight_round);

  const GlucoseMoment(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Unidad en la que se capturan todas las glucosas de la app.
const glucoseUnit = 'mg/dL';

/// Rango objetivo por defecto; cada cliente puede cambiarlo en Ajustes.
const defaultTargetMin = 70;
const defaultTargetMax = 130;

class GlucoseReading {
  const GlucoseReading(
    this.value,
    this.moment,
    this.at, {
    this.id = '',
    required this.patientId,
    this.unit = glucoseUnit,
    this.targetMin = defaultTargetMin,
    this.targetMax = defaultTargetMax,
    this.notes = '',
  });
  /// Identificador del registro en la base de datos.
  final String id;
  final int value;
  final GlucoseMoment moment;
  final DateTime at;

  /// Usuario (cliente) dueño del registro.
  final int patientId;

  /// Unidad y rango objetivo que se aplicaron cuando se hizo el registro
  /// (si el rango cambia después, los registros viejos no se alteran).
  final String unit;
  final int targetMin;
  final int targetMax;

  /// Observaciones escritas por quien registra (opcional).
  final String notes;

  bool get isLow => value < targetMin;
  bool get isHigh => value > targetMax;
  bool get outOfRange => isLow || isHigh;
}

// ───────────── Medicamento ─────────────

class Medication {
  Medication({
    required this.id,
    required this.name,
    required this.dose,
    required this.when,
    required this.time,
    this.taken = false,
    this.skipped = false,
    this.active = true,
    Set<int>? days,
  }) : days = days ?? {1, 2, 3, 4, 5, 6, 7};
  final String id;
  String name;
  String dose;
  String when; // frecuencia / momento: «con el desayuno»
  TimeOfDay time;
  bool taken;

  /// Días de la semana en que se toma (1 = lunes … 7 = domingo).
  Set<int> days;

  /// ¿Hoy le toca?
  bool get takesToday => days.contains(DateTime.now().weekday);

  /// Un medicamento desactivado ya no se programa, pero conserva su
  /// historial de tomas (nunca se borra).
  bool active;

  /// `true` si hoy se indicó que NO se tomó.
  bool skipped;

  bool get pending => active && takesToday && !taken && !skipped;

  String get detail => when.isEmpty ? dose : '$dose · $when';
}

// ───────────── Toma de medicamento ─────────────

/// Una toma queda ligada al usuario (cliente) dueño de los datos mediante
/// [patientId], y al medicamento mediante [medicationId]. Se conserva siempre
/// para el historial, aunque el medicamento cambie.
class MedicationIntake {
  const MedicationIntake({
    required this.id,
    required this.patientId,
    required this.medicationId,
    required this.medicationName,
    required this.at,
    required this.taken,
  });
  final String id;
  final int patientId;
  final String medicationId;
  final String medicationName;
  final DateTime at;

  /// `true` = se tomó, `false` = se indicó que no se tomó.
  final bool taken;
}

// ───────────── Mensaje motivacional ─────────────

/// Mensaje que se muestra en el Dashboard y en Motivación.
/// [patientId] es la relación con Usuario: `null` = mensaje GLOBAL (lo ven
/// todos); con un id = mensaje personalizado de ese cliente.
class MotivationalMessage {
  const MotivationalMessage(this.id, this.text, {this.patientId});
  final int id;
  final String text;
  final int? patientId;

  bool get isGlobal => patientId == null;
}

// ───────────── Historial (vista derivada) ─────────────

/// El historial no es una tabla propia: es una vista de solo lectura que
/// junta las glucosas y las tomas del cliente en orden cronológico.
/// Cada entrada tiene una glucosa o una toma.
class HistoryEntry {
  const HistoryEntry(
      {required this.patientId,
      required this.at,
      this.reading,
      this.intake});

  /// Usuario (cliente) al que pertenece la entrada.
  final int patientId;
  final DateTime at;
  final GlucoseReading? reading;
  final MedicationIntake? intake;
}

enum HistoryFilter {
  todo('Todo'),
  glucosa('Glucosa'),
  tomas('Tomas');

  const HistoryFilter(this.label);
  final String label;
}

// ───────────── Recordatorio ─────────────

enum ReminderKind {
  medicamento('Medicamento', 'Tomar medicamento', Icons.medication_outlined),
  glucosa('Medir glucosa', 'Medir glucosa', Icons.water_drop_outlined),
  cita('Cita médica', 'Cita con el médico', Icons.event_outlined);

  const ReminderKind(this.label, this.defaultTitle, this.icon);
  final String label;
  final String defaultTitle;
  final IconData icon;
}

class Reminder {
  Reminder({
    required this.id,
    required this.kind,
    required this.title,
    required this.time,
    required this.date,
    required this.daily,
    this.active = true,
    this.completed = false,
    this.medicationId,
    this.weekdays,
  });
  final String id;
  ReminderKind kind;
  String title;
  TimeOfDay time;
  DateTime date;
  bool daily;
  bool active;

  /// `true` cuando ya se hizo lo que recordaba (se puede deshacer).
  bool completed;

  /// Solo recordatorios de tipo medicamento: el medicamento al que están
  /// vinculados (`Medication.id`). Si el medicamento cambia o se desactiva,
  /// el recordatorio lo sigue.
  String? medicationId;

  /// Solo para recordatorios diarios: los días en que suena (`null` = todos).
  /// En los vinculados a un medicamento sigue los días del medicamento.
  Set<int>? weekdays;

  bool get isToday => daily
      ? (weekdays?.contains(DateTime.now().weekday) ?? true)
      : isSameDay(date, DateTime.now());

  String get subtitle {
    if (daily) {
      return weekdays == null ? 'Todos los días' : weekdaysLabel(weekdays!);
    }
    final d = daysFromToday(date);
    if (d == 0) return 'Hoy';
    if (d == 1) return 'Mañana';
    return longDate(date);
  }
}

// ───────────── Alimento / RecomendaciónAlimentaria ─────────────

/// Categorías para clasificar los alimentos.
const foodCategories = [
  'Bebidas',
  'Panes y dulces',
  'Frituras',
  'Verduras y proteínas',
  'Cereales y frutas',
  'Leguminosas',
  'Otros',
];

/// Recomendación alimentaria: una regla por categoría que dice si conviene
/// evitar ([restringida] = true) o preferir esos alimentos.
class FoodRecommendation {
  FoodRecommendation({
    required this.id,
    required this.categoria,
    required this.descripcion,
    required this.restringida,
  });
  final String id;
  String categoria;
  String descripcion;
  bool restringida;
}

/// Alimento del catálogo. Cada alimento pertenece a UNA recomendación
/// ([recomendacion]); de ahí sale si está restringido o recomendado.
class FoodItem {
  FoodItem({
    required this.id,
    required this.nombre,
    required this.recomendacion,
    this.categoria = 'Otros',
    this.descripcion = '',
  });
  final String id;
  final String nombre;
  final String categoria;
  final String descripcion;
  final FoodRecommendation recomendacion;

  bool get restringido => recomendacion.restringida;
}

// ───────────── Historial de alimentos (lo que se comió) ─────────────

enum FoodMeal {
  desayuno('Desayuno', Icons.free_breakfast_outlined),
  comida('Comida', Icons.lunch_dining_outlined),
  cena('Cena', Icons.dinner_dining_outlined),
  colacion('Colación', Icons.apple_outlined);

  const FoodMeal(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Un alimento que el cliente comió. Pertenece al cliente ([patientId]) y se
/// conserva en el historial.
class FoodLog {
  const FoodLog({
    required this.id,
    required this.patientId,
    required this.nombre,
    required this.meal,
    required this.at,
    this.restringido = false,
  });
  final String id;
  final int patientId;
  final String nombre;
  final FoodMeal meal;
  final DateTime at;

  /// `true` si el alimento está en la lista de restringidos al registrarlo.
  final bool restringido;
}

// ───────────── Preferencias ─────────────

enum TextSizeOption {
  normal('Normal', 1.0),
  grande('Grande', 1.15),
  muyGrande('Muy grande', 1.3);

  const TextSizeOption(this.label, this.scale);
  final String label;
  final double scale;
}

enum ThemeOption {
  claro('Claro'),
  oscuro('Oscuro');

  const ThemeOption(this.label);
  final String label;
}

// ───────────── Roles y permisos ─────────────

enum Permission {
  registrarGlucosa,
  verHistorial,
  verMedicamentos,
  agregarMedicamento,
  marcarToma,
  verAlimentacion,
  registrarAlimentos,
  editarAlimentacion,
  verRecordatorios,
  administrarRecordatorios,
  verMotivacion,
  compartirAcceso,
  configurarRango,
}

/// Tres perfiles de la aplicación. Los permisos se definen aquí, en un solo
/// lugar: las rutas, los botones y el estado consultan esta misma tabla.
enum UserRole {
  cliente(
    'Cliente',
    'Eres el usuario principal: llevas el control de tu propia salud '
        '(glucosa, medicamentos, recordatorios y alimentación) y decides quién '
        'te acompaña.',
    Icons.person_outline,
    {
      Permission.registrarGlucosa,
      Permission.verHistorial,
      Permission.verMedicamentos,
      Permission.agregarMedicamento,
      Permission.marcarToma,
      Permission.verAlimentacion,
      Permission.registrarAlimentos,
      Permission.verRecordatorios,
      Permission.administrarRecordatorios,
      Permission.verMotivacion,
      Permission.compartirAcceso,
      Permission.configurarRango,
    },
  ),
  operador(
    'Operador',
    'Acompañas a un cliente: registras su glucosa, marcas sus tomas y '
        'administras sus recordatorios. No cambias sus medicamentos.',
    Icons.volunteer_activism_outlined,
    {
      Permission.registrarGlucosa,
      Permission.verHistorial,
      Permission.verMedicamentos,
      Permission.marcarToma,
      Permission.verAlimentacion,
      Permission.verRecordatorios,
      Permission.administrarRecordatorios,
      Permission.verMotivacion,
    },
  ),
  administrador(
    'Administrador',
    'Supervisas a un cliente: consultas su historial, administras sus '
        'medicamentos, recordatorios y recomendaciones alimentarias. No '
        'registras su glucosa.',
    Icons.admin_panel_settings_outlined,
    {
      Permission.verHistorial,
      Permission.verMedicamentos,
      Permission.agregarMedicamento,
      Permission.verAlimentacion,
      Permission.registrarAlimentos,
      Permission.editarAlimentacion,
      Permission.verRecordatorios,
      Permission.administrarRecordatorios,
      Permission.verMotivacion,
      Permission.configurarRango,
    },
  );

  const UserRole(this.label, this.description, this.icon, this.permissions);
  final String label;
  final String description;
  final IconData icon;
  final Set<Permission> permissions;

  bool get isCliente => this == UserRole.cliente;
}

// ───────────── Usuario ─────────────

class AppUser {
  AppUser({
    required this.id,
    required this.nombre,
    required this.correo,
    required this.role,
    this.fechaNacimiento,
    this.sexo = '',
    this.objetivo = '',
    this.telefonoEmergencia = '',
    this.linkCode,
    List<int>? patientIds,
    this.textSize = TextSizeOption.grande,
    this.notificaciones = true,
    this.targetMin = defaultTargetMin,
    this.targetMax = defaultTargetMax,
    this.theme = ThemeOption.claro,
  })  : patientIds = patientIds ?? [],
        activePatientId =
            (patientIds != null && patientIds.isNotEmpty) ? patientIds.first : null;

  final int id;
  String nombre;
  final String correo;
  final UserRole role;
  DateTime? fechaNacimiento;
  String sexo;
  String objetivo;

  /// Teléfono del familiar al que llama el botón de emergencia.
  String telefonoEmergencia;

  /// Solo clientes: código que comparte para dar acceso a su información.
  final String? linkCode;

  /// Solo operadores y administradores: ids de TODOS los clientes a los que
  /// acompañan (pueden ser varios con una sola cuenta).
  final List<int> patientIds;

  /// Cliente que se está viendo ahora (uno de [patientIds]).
  int? activePatientId;

  // Preferencias
  TextSizeOption textSize;
  bool notificaciones;
  ThemeOption theme;

  /// Rango objetivo de glucosa (en [glucoseUnit]). Solo se usa en clientes:
  /// operador y administrador ven el rango del cliente que acompañan.
  int targetMin;
  int targetMax;

  /// Id del cliente cuyos datos de salud se ven y se editan.
  int get dataOwnerId => role.isCliente ? id : activePatientId ?? patientIds.first;

  String get firstName {
    final parts = nombre.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'Usuario' : parts.first;
  }
}
'@

Escribir 'lib\auth.dart' @'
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
'@

Escribir 'lib\state.dart' @'
import 'package:flutter/material.dart';

import 'auth.dart';
import 'database.dart';
import 'format.dart';
import 'models.dart';
import 'notifications.dart';

// Las pantallas importan solo state.dart y reciben los modelos desde aquí.
export 'auth.dart' show AuthException, validatePassword, isValidEmail;
export 'models.dart';

/// Mensajes motivacionales. Todos son GLOBALES (`patientId` nulo): los ven
/// todos los usuarios. Si se quisiera un mensaje personalizado, se crea con
/// `patientId` del cliente. El mensaje inicial cambia cada día del año.
const motivationalMessages = <MotivationalMessage>[
  MotivationalMessage(1, 'Cada pequeño paso cuenta. ¡Hoy lo estás haciendo muy bien!'),
  MotivationalMessage(2, 'Cuidarte hoy es el mejor regalo para tu yo de mañana.'),
  MotivationalMessage(3, 'Un vaso de agua, una caminata corta, una sonrisa: ¡todo suma!'),
  MotivationalMessage(4, 'Tu constancia vale más que la perfección.'),
  MotivationalMessage(5, 'Descansar también es cuidar tu salud.'),
  MotivationalMessage(6, 'Qué bueno tenerte aquí. ¡Sigue así!'),
];

/// Datos de salud de un cliente. Operadores y administradores vinculados
/// leen y escriben sobre este mismo objeto (según sus permisos).
class PatientData {
  PatientData({
    List<GlucoseReading>? readings,
    List<Medication>? meds,
    List<Reminder>? reminders,
    List<MedicationIntake>? intakes,
    List<FoodLog>? foodLogs,
  })  : readings = readings ?? [],
        meds = meds ?? [],
        reminders = reminders ?? [],
        intakes = intakes ?? [],
        foodLogs = foodLogs ?? [];

  final List<GlucoseReading> readings; // más reciente primero
  final List<Medication> meds;
  final List<Reminder> reminders;
  final List<MedicationIntake> intakes; // más reciente primero
  final List<FoodLog> foodLogs; // más reciente primero
}

class AppState extends ChangeNotifier {
  AppState({AuthRepository? auth, Database? db})
      : auth = auth ?? SupabaseAuthRepository(),
        db = db ?? Database();

  final AuthRepository auth;
  final Database db;
  final Map<int, PatientData> _data = {};

  /// Se llama cuando falla un guardado en Supabase (main.dart muestra un
  /// aviso en pantalla).
  void Function(String message)? onError;

  /// Guarda en Supabase «en segundo plano»: la pantalla se actualiza al
  /// instante y, si algo falla, se avisa con [onError].
  void _bg(Future<void> Function() save) {
    save().catchError((Object e) {
      debugPrint('Error al guardar en Supabase: $e');
      onError?.call('No se pudo guardar. Revisa tu conexión a internet.');
    });
  }

  // ───────── Sesión y permisos ─────────

  AppUser? user;

  bool get isSignedIn => user != null;

  bool can(Permission p) => user?.role.permissions.contains(p) ?? false;

  void _require(Permission p) {
    if (!can(p)) throw StateError('Acción no permitida para este rol: ${p.name}');
  }

  /// Cliente cuyos datos se están viendo (el propio usuario si es cliente).
  AppUser? get patient {
    final u = user;
    return u == null ? null : auth.findById(u.dataOwnerId);
  }

  PatientData get _d =>
      _data.putIfAbsent(user?.dataOwnerId ?? -1, () => PatientData());

  /// Devuelve `null` si todo salió bien, o el mensaje de error.
  Future<String?> signIn(String correo, String password) =>
      _enter(() => auth.signIn(correo, password));

  Future<String?> register({
    required String nombre,
    required String correo,
    required String password,
    required UserRole role,
    DateTime? fechaNacimiento,
    String sexo = '',
    String objetivo = '',
    String? linkCode,
    TextSizeOption? textSize,
  }) =>
      _enter(() async {
        final u = await auth.register(
          nombre: nombre,
          correo: correo,
          password: password,
          role: role,
          fechaNacimiento: fechaNacimiento,
          sexo: sexo,
          objetivo: objetivo,
          linkCode: linkCode,
        );
        // Preferencia elegida al crear la cuenta (onboarding).
        if (textSize != null) {
          u.textSize = textSize;
          await auth.saveUser(u);
        }
        return u;
      });

  /// Inicia la sesión y descarga todos los datos de Supabase.
  Future<String?> _enter(Future<AppUser> Function() getUser) async {
    try {
      final u = await getUser();
      await _loadData(u);
      user = u;
      notifyListeners();
      _setupNotifications();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('Error de Supabase: $e');
      return 'No hay conexión a internet. Revisa tu Wi-Fi o tus datos e intenta de nuevo.';
    }
  }

  /// Descarga el catálogo y los datos de todos los clientes que ve [u].
  Future<void> _loadData(AppUser u) async {
    final ids = u.role.isCliente ? [u.id] : u.patientIds;
    final catalog = await db.loadCatalog();
    final loaded = await Future.wait(ids.map(db.loadPatient));
    recommendations
      ..clear()
      ..addAll(catalog.$1);
    foods
      ..clear()
      ..addAll(catalog.$2);
    _data.clear();
    for (var i = 0; i < ids.length; i++) {
      _data[ids[i]] = loaded[i];
    }
  }

  // ───────── Varios clientes (operador / administrador) ─────────

  /// Clientes que el usuario puede ver. El cliente solo se ve a sí mismo.
  List<AppUser> get patients {
    final u = user;
    if (u == null) return const [];
    if (u.role.isCliente) return [u];
    return [
      for (final id in u.patientIds)
        if (auth.findById(id) != null) auth.findById(id)!,
    ];
  }

  /// Cambia el cliente que se está viendo (sin volver a iniciar sesión).
  void selectPatient(int id) {
    final u = user;
    if (u == null || u.role.isCliente || !u.patientIds.contains(id)) return;
    u.activePatientId = id;
    notifyListeners();
  }

  /// Vincula otro cliente con su código. Devuelve `null` si salió bien, o el
  /// mensaje de error.
  Future<String?> linkPatient(String code) async {
    final u = user;
    if (u == null || u.role.isCliente) return 'Solo operadores y administradores';
    try {
      final owner = await auth.linkPatient(u, code);
      _data[owner.id] = await db.loadPatient(owner.id);
      u.activePatientId = owner.id;
      notifyListeners();
      _syncNotifications();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('Error de Supabase: $e');
      return 'No hay conexión a internet. Revisa tu Wi-Fi o tus datos e intenta de nuevo.';
    }
  }

  // ───────── Sesión guardada (para el Splash) ─────────

  /// Si había una sesión activa (Supabase la guarda en el teléfono), la
  /// recupera. Devuelve `true` si lo logró; el Splash usa esto para ir
  /// directo al Dashboard.
  Future<bool> restoreSession() async {
    try {
      final u = await auth.restore();
      if (u == null) return false;
      await _loadData(u);
      user = u;
      notifyListeners();
      _setupNotifications();
      return true;
    } catch (e) {
      debugPrint('No se pudo recuperar la sesión: $e');
      return false;
    }
  }

  void signOut() {
    Notificaciones.cancelAll();
    _bg(auth.signOut);
    user = null;
    _data.clear();
    notifyListeners();
  }

  // ───────── Notificaciones ─────────

  Future<void> _setupNotifications() async {
    if (notificaciones) await Notificaciones.requestPermission();
    await _syncNotifications();
  }

  /// Vuelve a programar las notificaciones de todos los recordatorios que
  /// ve este usuario (los suyos o los de sus clientes).
  Future<void> _syncNotifications() async {
    final u = user;
    if (u == null || !u.notificaciones) {
      await Notificaciones.cancelAll();
      return;
    }
    final notices = <ReminderNotice>[];
    for (final entry in _data.entries) {
      final owner = auth.findById(entry.key);
      final body = u.role.isCliente || owner == null
          ? 'Abre Vida en Balance para ver el detalle.'
          : 'Recordatorio de ${owner.firstName}.';
      for (final r in entry.value.reminders) {
        notices.add(ReminderNotice(r, body));
      }
    }
    await Notificaciones.scheduleAll(notices);
  }

  /// Muestra una notificación de prueba (para la demostración).
  Future<void> testNotification() async {
    await Notificaciones.requestPermission();
    await Notificaciones.showTest();
  }

  String get displayName => user?.firstName ?? 'Usuario';

  // ───────── Preferencias y perfil ─────────

  TextSizeOption get textSize => user?.textSize ?? TextSizeOption.grande;

  void setTextSize(TextSizeOption o) {
    user?.textSize = o;
    _saveUser();
    notifyListeners();
  }

  ThemeOption get theme => user?.theme ?? ThemeOption.claro;

  void setTheme(ThemeOption o) {
    user?.theme = o;
    _saveUser();
    notifyListeners();
  }

  bool get notificaciones => user?.notificaciones ?? true;

  void setNotificaciones(bool v) {
    user?.notificaciones = v;
    _saveUser();
    notifyListeners();
    _setupNotifications(); // las programa o las borra
  }

  void _saveUser() {
    final u = user;
    if (u != null) _bg(() => auth.saveUser(u));
  }

  void saveProfile({
    required String nombre,
    DateTime? fechaNacimiento,
    required String sexo,
    required String objetivo,
    String? telefonoEmergencia,
  }) {
    final u = user;
    if (u == null) return;
    if (nombre.trim().isNotEmpty) u.nombre = nombre.trim();
    u.fechaNacimiento = fechaNacimiento;
    u.sexo = sexo;
    u.objetivo = objetivo.trim();
    if (telefonoEmergencia != null) {
      u.telefonoEmergencia = telefonoEmergencia.trim();
    }
    _saveUser();
    notifyListeners();
  }

  // ───────── Glucosa ─────────

  List<GlucoseReading> get readings => _d.readings;

  GlucoseReading? get lastReading =>
      readings.isEmpty ? null : readings.first;

  GlucoseReading addReading(int value, GlucoseMoment moment,
      {DateTime? at, String notes = ''}) {
    _require(Permission.registrarGlucosa);
    _checkValue(value);
    final when = at ?? DateTime.now();
    if (when.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      throw ArgumentError('La fecha y hora no pueden ser futuras');
    }
    // Se guarda con la unidad y el rango objetivo vigentes del cliente.
    final r = GlucoseReading(value, moment, when,
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        patientId: user!.dataOwnerId,
        targetMin: targetMin,
        targetMax: targetMax,
        notes: notes.trim());
    readings.add(r);
    readings.sort((a, b) => b.at.compareTo(a.at)); // más reciente primero
    _bg(() => db.saveReading(r));
    notifyListeners();
    return r;
  }

  /// Corrige un registro existente (la app pide confirmación antes). Conserva
  /// la unidad y el rango con los que se registró originalmente.
  GlucoseReading updateReading(GlucoseReading old,
      {required int value,
      required GlucoseMoment moment,
      required DateTime at,
      String notes = ''}) {
    _require(Permission.registrarGlucosa);
    _checkValue(value);
    final i = readings.indexWhere((r) => identical(r, old));
    if (i < 0) throw StateError('El registro ya no existe');
    final r = GlucoseReading(value, moment, at,
        id: old.id,
        patientId: old.patientId,
        unit: old.unit,
        targetMin: old.targetMin,
        targetMax: old.targetMax,
        notes: notes.trim());
    readings[i] = r;
    readings.sort((a, b) => b.at.compareTo(a.at));
    _bg(() => db.saveReading(r));
    notifyListeners();
    return r;
  }

  void _checkValue(int value) {
    if (value < 20 || value > 600) {
      throw ArgumentError('Glucosa fuera del rango fisiológico (20–600 mg/dL)');
    }
  }

  // ───────── Rango objetivo (por cliente) ─────────

  String get glucoseUnitLabel => glucoseUnit;

  int get targetMin => patient?.targetMin ?? defaultTargetMin;
  int get targetMax => patient?.targetMax ?? defaultTargetMax;

  /// Valida y guarda el rango objetivo del cliente. Devuelve `null` si todo
  /// salió bien, o el mensaje de error. Debe definirse con el usuario o su
  /// profesional de salud.
  String? setTargetRange(int min, int max) {
    _require(Permission.configurarRango);
    if (min < 40 || min > 120) {
      return 'El mínimo debe estar entre 40 y 120 $glucoseUnit';
    }
    if (max < 100 || max > 300) {
      return 'El máximo debe estar entre 100 y 300 $glucoseUnit';
    }
    if (min >= max) return 'El mínimo debe ser menor que el máximo';
    final p = patient;
    if (p == null) return 'No hay un cliente seleccionado';
    p.targetMin = min;
    p.targetMax = max;
    _bg(() => auth.saveUser(p));
    notifyListeners();
    return null;
  }

  /// Lecturas de los últimos 7 días (hoy incluido).
  List<GlucoseReading> get lastWeekReadings {
    final from = dateOnly(DateTime.now()).subtract(const Duration(days: 6));
    return readings.where((r) => !r.at.isBefore(from)).toList();
  }

  /// Promedio diario de los últimos 7 días, del más antiguo a hoy.
  /// Un día sin lecturas devuelve 0.
  List<MapEntry<DateTime, double>> get dailyAverages {
    final today = dateOnly(DateTime.now());
    return [
      for (var i = 6; i >= 0; i--)
        () {
          final day = today.subtract(Duration(days: i));
          final vals =
              readings.where((r) => isSameDay(r.at, day)).map((r) => r.value);
          final avg =
              vals.isEmpty ? 0.0 : vals.reduce((a, b) => a + b) / vals.length;
          return MapEntry(day, avg);
        }()
    ];
  }

  // ───────── Medicamentos ─────────

  List<Medication> get meds => _d.meds;

  /// Medicamentos activos (los desactivados solo se ven con el filtro).
  List<Medication> get activeMeds => meds.where((m) => m.active).toList();

  /// Medicamentos que se deben tomar hoy (activos y que tocan hoy).
  List<Medication> get todayMeds =>
      meds.where((m) => m.active && m.takesToday).toList();

  int get takenCount => todayMeds.where((m) => m.taken).length;

  int get pendingCount => meds.where((m) => m.pending).length;

  Medication? get nextMed {
    for (final m in meds) {
      if (m.pending) return m;
    }
    return null;
  }

  /// Tomas registradas del cliente (se conservan para el historial).
  List<MedicationIntake> get intakes => _d.intakes;

  void takeMed(Medication m) => _recordIntake(m, taken: true);

  /// Indica que NO se tomó el medicamento (también queda en el historial).
  void skipMed(Medication m) => _recordIntake(m, taken: false);

  void _recordIntake(Medication m, {required bool taken}) {
    _require(Permission.marcarToma);
    if (!m.pending) return; // ya tiene una respuesta hoy
    m.taken = taken;
    m.skipped = !taken;
    final intake = MedicationIntake(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      patientId: user!.dataOwnerId, // la toma pertenece al cliente
      medicationId: m.id,
      medicationName: m.name,
      at: DateTime.now(),
      taken: taken,
    );
    intakes.insert(0, intake);
    _bg(() => db.saveIntake(intake));
    notifyListeners();
  }

  void updateMed(Medication m,
      {required String name,
      required String dose,
      required String when,
      required TimeOfDay time,
      Set<int>? days}) {
    _require(Permission.agregarMedicamento);
    if (days != null) m.days = {...days};
    m.name = name.trim();
    m.dose = dose.trim();
    m.when = when;
    m.time = time;
    // Los recordatorios vinculados siguen al medicamento.
    final owner = user!.dataOwnerId;
    for (final r in reminders.where((r) => r.medicationId == m.id)) {
      r.time = time;
      r.title = 'Tomar ${m.name}';
      r.weekdays = m.days.length == 7 ? null : {...m.days};
      _bg(() => db.saveReminder(r, owner));
    }
    _bg(() => db.saveMed(m, owner));
    _sortMeds();
    _sortReminders();
    notifyListeners();
    _syncNotifications();
  }

  /// «Dar de baja» = desactivar. Las tomas anteriores se conservan.
  void setMedActive(Medication m, bool active) {
    _require(Permission.agregarMedicamento);
    m.active = active;
    final owner = user!.dataOwnerId;
    _bg(() => db.saveMed(m, owner));
    // Sus recordatorios se apagan al desactivarlo y se encienden al activarlo.
    for (final r in reminders.where((r) => r.medicationId == m.id)) {
      r.active = active;
      _bg(() => db.saveReminder(r, owner));
    }
    notifyListeners();
    _syncNotifications();
  }

  Medication? medById(String id) {
    for (final m in meds) {
      if (m.id == id) return m;
    }
    return null;
  }

  void _sortMeds() => meds.sort((a, b) => (a.time.hour * 60 + a.time.minute)
      .compareTo(b.time.hour * 60 + b.time.minute));

  // ───────── Historial (vista derivada) ─────────

  /// Glucosas y tomas del cliente en un solo listado, de la más reciente a
  /// la más antigua. No guarda datos propios.
  ///
  /// Se puede filtrar por tipo, por día y (solo glucosa) por momento.
  List<HistoryEntry> history(
      [HistoryFilter filter = HistoryFilter.todo,
      DateTime? day,
      GlucoseMoment? moment]) {
    final list = <HistoryEntry>[
      if (filter != HistoryFilter.tomas)
        for (final r in readings)
          if (moment == null || r.moment == moment)
            HistoryEntry(patientId: r.patientId, at: r.at, reading: r),
      // Si se filtra por momento de glucosa, las tomas no aplican.
      if (filter != HistoryFilter.glucosa && moment == null)
        for (final i in intakes)
          HistoryEntry(patientId: i.patientId, at: i.at, intake: i),
    ];
    if (day != null) list.removeWhere((e) => !isSameDay(e.at, day));
    list.sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  void addMed(Medication m) {
    _require(Permission.agregarMedicamento);
    meds.add(m);
    _bg(() => db.saveMed(m, user!.dataOwnerId));
    _sortMeds();
    notifyListeners();
  }

  // ───────── Recordatorios ─────────

  List<Reminder> get reminders => _d.reminders;

  void toggleReminder(Reminder r, bool value) {
    _require(Permission.administrarRecordatorios);
    r.active = value;
    _saveReminder(r);
  }

  void completeReminder(Reminder r, bool value) {
    _require(Permission.administrarRecordatorios);
    r.completed = value;
    _saveReminder(r);
  }

  /// Guarda el recordatorio, refresca la pantalla y reprograma las
  /// notificaciones.
  void _saveReminder(Reminder r) {
    final owner = user!.dataOwnerId;
    _bg(() => db.saveReminder(r, owner));
    notifyListeners();
    _syncNotifications();
  }

  void updateReminder(Reminder r,
      {required ReminderKind kind,
      required String title,
      required TimeOfDay time,
      required DateTime date,
      required bool daily,
      String? medicationId}) {
    _require(Permission.administrarRecordatorios);
    r.kind = kind;
    r.medicationId = kind == ReminderKind.medicamento ? medicationId : null;
    r.title = title;
    r.time = time;
    r.date = date;
    r.daily = daily;
    _sortReminders();
    _saveReminder(r);
  }

  void _sortReminders() => reminders.sort((a, b) {
        final da = DateTime(
            a.date.year, a.date.month, a.date.day, a.time.hour, a.time.minute);
        final db = DateTime(
            b.date.year, b.date.month, b.date.day, b.time.hour, b.time.minute);
        return da.compareTo(db);
      });

  void addReminder(Reminder r) {
    _require(Permission.administrarRecordatorios);
    reminders.add(r);
    _sortReminders();
    _saveReminder(r);
  }

  // ───────── Alimentación (catálogo común) ─────────

  /// Recomendaciones alimentarias (categoría, descripción y si es restringida).
  /// Se descargan de Supabase al iniciar sesión.
  final List<FoodRecommendation> recommendations = [];

  /// Catálogo de alimentos (también viene de Supabase).
  final List<FoodItem> foods = [];

  void addFood(String nombre,
      {required FoodRecommendation recomendacion,
      String categoria = 'Otros',
      String descripcion = ''}) {
    _require(Permission.editarAlimentacion);
    final f = FoodItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombre.trim(),
      categoria: categoria,
      descripcion: descripcion.trim(),
      recomendacion: recomendacion,
    );
    foods.add(f);
    _bg(() => db.saveFood(f));
    notifyListeners();
  }

  void addRecommendation(
      {required String categoria,
      required String descripcion,
      required bool restringida}) {
    _require(Permission.editarAlimentacion);
    final r = FoodRecommendation(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      categoria: categoria,
      descripcion: descripcion.trim(),
      restringida: restringida,
    );
    recommendations.add(r);
    _bg(() => db.saveRecommendation(r));
    notifyListeners();
  }

  /// Alimentos que pertenecen a una recomendación.
  List<FoodItem> foodsOf(FoodRecommendation r) =>
      foods.where((f) => identical(f.recomendacion, r)).toList();

  /// Quita una recomendación solo si ya no tiene alimentos asociados.
  /// Devuelve `false` si no se pudo.
  bool removeRecommendation(FoodRecommendation r) {
    _require(Permission.editarAlimentacion);
    if (foodsOf(r).isNotEmpty) return false;
    recommendations.remove(r);
    _bg(() => db.deleteRecommendation(r.id));
    notifyListeners();
    return true;
  }

  // ───────── Historial de alimentos ─────────

  List<FoodLog> get foodLogs => _d.foodLogs;

  /// Registra algo que el cliente comió. Si el nombre coincide con un
  /// alimento restringido del catálogo, queda marcado.
  void addFoodLog(String nombre, FoodMeal meal) {
    _require(Permission.registrarAlimentos);
    final n = nombre.trim();
    if (n.isEmpty) return;
    final restringido = foods.any(
        (f) => f.restringido && f.nombre.toLowerCase() == n.toLowerCase());
    final log = FoodLog(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      patientId: user!.dataOwnerId,
      nombre: n,
      meal: meal,
      at: DateTime.now(),
      restringido: restringido,
    );
    foodLogs.insert(0, log);
    _bg(() => db.saveFoodLog(log));
    notifyListeners();
  }

  void removeFood(FoodItem f) {
    _require(Permission.editarAlimentacion);
    foods.removeWhere((x) => x.id == f.id);
    _bg(() => db.deleteFood(f.id));
    notifyListeners();
  }

  // ───────── Motivación ─────────

  // El mensaje inicial cambia cada día del año.
  int messageIndex = DateTime.now()
          .difference(DateTime(DateTime.now().year))
          .inDays %
      motivationalMessages.length;

  String get message => motivationalMessages[messageIndex].text;

  void nextMessage() {
    messageIndex = (messageIndex + 1) % motivationalMessages.length;
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope no encontrado en el árbol de widgets');
    return scope!.notifier!;
  }
}
'@

Escribir 'lib\views\ajustes_view.dart' @'
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// 13 · Ajustes
class AjustesScreen extends StatelessWidget {
  const AjustesScreen({super.key});

  Future<void> _copyCode(BuildContext context, String code) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: code));
    messenger.showSnackBar(
      const SnackBar(content: Text('Código copiado')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final user = s.user!;

    return AppScaffold(
      title: 'Ajustes',
      showNav: true,
      tab: NavTab.ajustes,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader('Perfil'),
          SoftCard(
            child: Row(
              children: [
                const _Avatar(size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.nombre,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(user.role.label,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, Routes.perfil),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Editar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.forest,
                    side: const BorderSide(color: AppColors.sageLine),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                ),
              ],
            ),
          ),
          if (s.can(Permission.compartirAcceso) && user.linkCode != null) ...[
            const _SectionHeader('Dar acceso a mi familiar o médico'),
            SoftCard(
              color: AppColors.sageSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Comparte este código solo con quien quieras que '
                    'acompañe tu salud. Lo pedirán al crear su cuenta.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(user.linkCode!,
                            style: const TextStyle(
                                fontSize: 22,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.forestDark)),
                      ),
                      IconButton(
                        tooltip: 'Copiar código',
                        icon: const Icon(Icons.copy, color: AppColors.forest),
                        onPressed: () => _copyCode(context, user.linkCode!),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            const _SectionHeader('Acompañando a'),
            RoleBanner(role: user.role, patientName: s.patient?.nombre),
            const SizedBox(height: 12),
            const PatientSwitcher(),
            const _VincularCard(),
          ],
          const _SectionHeader('Rango objetivo de glucosa'),
          _RangoObjetivoCard(key: ValueKey(user.dataOwnerId)),
          const _SectionHeader('Tamaño del texto'),
          Row(
            children: [
              for (final o in TextSizeOption.values)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                        right: o == TextSizeOption.muyGrande ? 0 : 10),
                    child: _SizeTile(
                      option: o,
                      selected: s.textSize == o,
                      onTap: () => s.setTextSize(o),
                    ),
                  ),
                ),
            ],
          ),
          const _SectionHeader('Tema'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in ThemeOption.values)
                ChoiceChipTile(
                  label: o.label,
                  selected: s.theme == o,
                  onTap: () => s.setTheme(o),
                ),
            ],
          ),
          const _SectionHeader('Notificaciones'),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Recibir recordatorios',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  value: s.notificaciones,
                  onChanged: s.setNotificaciones,
                ),
                const Text(
                  'Por tu privacidad, las notificaciones no muestran valores de '
                  'glucosa ni datos de salud.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                if (s.notificaciones)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: s.testNotification,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Probar notificación'),
                    ),
                  ),
              ],
            ),
          ),
          const _SectionHeader('Vista previa'),
          const SoftCard(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hoy es un gran día',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('Así se verá el texto en toda la aplicación.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted)),
              ],
            ),
          ),
          const DisclaimerNote(),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () {
                // Primero se quitan las pantallas con datos y luego se cierra
                // la sesión, para que ninguna se reconstruya sin usuario.
                Navigator.pushNamedAndRemoveUntil(
                    context, Routes.login, (_) => false);
                s.signOut();
              },
              icon: const Icon(Icons.logout, size: 20),
              label: const Text('Cerrar sesión',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Text('Balance', style: scriptStyle(30, color: AppColors.sage)),
                const Text('Versión 1.0',
                    style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Permite a un operador/administrador vincular a otra persona con su código,
/// sin crear otra cuenta ni volver a iniciar sesión.
class _VincularCard extends StatefulWidget {
  const _VincularCard();

  @override
  State<_VincularCard> createState() => _VincularCardState();
}

class _VincularCardState extends State<_VincularCard> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final s = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final error = await s.linkPatient(_code.text);
    if (!mounted) return;
    setState(() => _error = error);
    if (error == null) {
      _code.clear();
      messenger.showSnackBar(
          const SnackBar(content: Text('Persona vinculada')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      color: AppColors.sageSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Vincular a otra persona',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
            'Escribe el código que te dio el cliente. Con la misma cuenta '
            'puedes cuidar a todas las personas que quieras.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          IconTextField(
            controller: _code,
            icon: Icons.link,
            hint: 'Ej. VIDA-2026',
            textCapitalization: TextCapitalization.characters,
            errorText: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: _link,
              child: const Text('Vincular',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Unidad y rango objetivo de glucosa del cliente. Lo edita el cliente o su
/// administrador; el operador solo lo consulta.
class _RangoObjetivoCard extends StatefulWidget {
  const _RangoObjetivoCard({super.key});

  @override
  State<_RangoObjetivoCard> createState() => _RangoObjetivoCardState();
}

class _RangoObjetivoCardState extends State<_RangoObjetivoCard> {
  final _min = TextEditingController();
  final _max = TextEditingController();
  bool _loaded = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AppScope no se puede leer en initState: se cargan los valores una vez.
    if (!_loaded) {
      final s = AppScope.of(context);
      _min.text = '${s.targetMin}';
      _max.text = '${s.targetMax}';
      _loaded = true;
    }
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _save() {
    final min = int.tryParse(_min.text.trim());
    final max = int.tryParse(_max.text.trim());
    if (min == null || max == null) {
      setState(() => _error = 'Escribe solo números enteros');
      return;
    }
    final error = AppScope.of(context).setTargetRange(min, max);
    setState(() => _error = error);
    if (error == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Rango guardado')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canEdit = s.can(Permission.configurarRango);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Unidad: $glucoseUnit',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
            'Defínelo con tu profesional de salud. Las alertas son solo '
            'informativas: no son un diagnóstico ni sustituyen la atención médica.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (canEdit) ...[
            Row(
              children: [
                Expanded(
                  child: IconTextField(
                    controller: _min,
                    icon: Icons.arrow_downward,
                    hint: 'Mínimo',
                    keyboardType: TextInputType.number,
                    textCapitalization: TextCapitalization.none,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IconTextField(
                    controller: _max,
                    icon: Icons.arrow_upward,
                    hint: 'Máximo',
                    keyboardType: TextInputType.number,
                    textCapitalization: TextCapitalization.none,
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              ErrorBanner(_error!),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Guardar rango',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ] else
            Text('Rango actual: ${s.targetMin}–${s.targetMax} $glucoseUnit',
                style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
      );
}

class _SizeTile extends StatelessWidget {
  const _SizeTile(
      {required this.option, required this.selected, required this.onTap});
  final TextSizeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // La «A» de muestra usa un tamaño fijo propio para que la comparación
    // sea visible incluso con el escalado global ya aplicado.
    final sample = switch (option) {
      TextSizeOption.normal => 16.0,
      TextSizeOption.grande => 22.0,
      TextSizeOption.muyGrande => 28.0,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: 'Texto ${option.label}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Text('A',
                  style: TextStyle(
                      fontSize: sample,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.forest : AppColors.ink)),
              const SizedBox(height: 4),
              Text(option.label,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
            color: AppColors.sage, shape: BoxShape.circle),
        child: Icon(Icons.person_outline,
            size: size * 0.55, color: Colors.white),
      );
}

/// 14 · Mi perfil
class MiPerfilScreen extends StatefulWidget {
  const MiPerfilScreen({super.key});

  @override
  State<MiPerfilScreen> createState() => _MiPerfilScreenState();
}

class _MiPerfilScreenState extends State<MiPerfilScreen> {
  static const _sexOptions = ['Femenino', 'Masculino', 'Otro'];

  TextEditingController? _name;
  TextEditingController? _goal;
  TextEditingController? _email;
  TextEditingController? _phone;
  DateTime? _birth;
  String _sex = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_name == null) {
      final u = AppScope.of(context).user!;
      _name = TextEditingController(text: u.nombre);
      _goal = TextEditingController(text: u.objetivo);
      _email = TextEditingController(text: u.correo);
      _phone = TextEditingController(text: u.telefonoEmergencia);
      _birth = u.fechaNacimiento;
      _sex = u.sexo;
    }
  }

  @override
  void dispose() {
    _name?.dispose();
    _goal?.dispose();
    _email?.dispose();
    _phone?.dispose();
    super.dispose();
  }

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 60, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (d != null) setState(() => _birth = d);
  }

  void _save() {
    AppScope.of(context).saveProfile(
      nombre: _name!.text,
      fechaNacimiento: _birth,
      sexo: _sex,
      objetivo: _goal!.text,
      telefonoEmergencia: _phone!.text,
    );
    Navigator.pop(context); // vuelve a Ajustes
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user!;
    final first = _name!.text.trim().isEmpty
        ? 'Usuario'
        : _name!.text.trim().split(RegExp(r'\s+')).first;

    return AppScaffold(
      title: 'Mi perfil',
      bottomAction: PrimaryButton(
        label: 'Guardar',
        icon: Icons.check,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Center(child: _Avatar(size: 88)),
          const FieldLabel('¿Cómo te llamas?'),
          IconTextField(
            controller: _name!,
            icon: Icons.person_outline,
            hint: 'Tu nombre',
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const FieldLabel('Correo (no se puede cambiar aquí)'),
          IconTextField(
            controller: _email!,
            icon: Icons.mail_outline,
            enabled: false,
          ),
          const FieldLabel('Fecha de nacimiento'),
          PickerField(
            icon: Icons.cake_outlined,
            text: _birth == null ? 'Elegir fecha' : fmtFullDate(_birth!),
            onTap: _pickBirth,
          ),
          const FieldLabel('Sexo'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in _sexOptions)
                ChoiceChipTile(
                  label: o,
                  selected: _sex == o,
                  onTap: () => setState(() => _sex = _sex == o ? '' : o),
                ),
            ],
          ),
          if (user.role.isCliente) ...[
            const FieldLabel('Mi objetivo'),
            IconTextField(
              controller: _goal!,
              icon: Icons.flag_outlined,
              hint: 'Ej. Mantener mi glucosa en rango',
            ),
            const FieldLabel('Teléfono de emergencia (familiar)'),
            IconTextField(
              controller: _phone!,
              icon: Icons.phone_outlined,
              hint: 'Ej. 4181234567',
              keyboardType: TextInputType.phone,
            ),
          ],
          const FieldLabel('Tipo de usuario'),
          RoleBanner(role: user.role),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8DC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Tu nombre aparecerá en el saludo de inicio: «¡Hola, $first!»',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
'@

Escribir 'lib\views\alimentacion_view.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// 09 · Mi alimentación
/// Todos los roles consultan las recomendaciones, los alimentos y el historial
/// de lo que se ha comido; solo el administrador puede modificarlos.
class AlimentacionScreen extends StatefulWidget {
  const AlimentacionScreen({super.key});

  @override
  State<AlimentacionScreen> createState() => _AlimentacionScreenState();
}

enum _Vista {
  recomendaciones('Recomendaciones'),
  alimentos('Alimentos'),
  historial('Lo que he comido');

  const _Vista(this.label);
  final String label;
}

class _AlimentacionScreenState extends State<AlimentacionScreen> {
  _Vista _vista = _Vista.recomendaciones;
  final _search = TextEditingController();
  String? _cat; // categoría elegida (null = todas)

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _removeFood(AppState s, FoodItem f) async {
    if (await _confirm('¿Quitar ${f.nombre}?',
        'Se quitará de la lista de alimentos.', 'Quitar')) {
      s.removeFood(f);
    }
  }

  Future<void> _removeRecommendation(
      AppState s, FoodRecommendation r) async {
    if (!await _confirm('¿Quitar la recomendación de ${r.categoria}?',
        'Solo se puede quitar si ya no tiene alimentos asociados.', 'Quitar')) {
      return;
    }
    if (!s.removeRecommendation(r) && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('No se puede quitar: tiene alimentos asociados')));
    }
  }

  Future<void> _logFood() async {
    final state = AppScope.of(context);
    final result = await showDialog<({String nombre, FoodMeal meal})>(
      context: context,
      builder: (_) => _LogFoodDialog(suggestions: state.foods),
    );
    if (result != null) state.addFoodLog(result.nombre, result.meal);
  }

  Future<void> _addFood() async {
    final state = AppScope.of(context);
    if (state.recommendations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Primero agrega una recomendación')));
      return;
    }
    final result = await showDialog<
        ({
          String nombre,
          FoodRecommendation recomendacion,
          String categoria,
          String descripcion
        })>(
      context: context,
      builder: (_) => _AddFoodDialog(recommendations: state.recommendations),
    );
    if (result != null) {
      state.addFood(result.nombre,
          recomendacion: result.recomendacion,
          categoria: result.categoria,
          descripcion: result.descripcion);
    }
  }

  Future<void> _addRecommendation() async {
    final state = AppScope.of(context);
    final result = await showDialog<
        ({String categoria, String descripcion, bool restringida})>(
      context: context,
      builder: (_) => const _AddRecommendationDialog(),
    );
    if (result != null) {
      state.addRecommendation(
          categoria: result.categoria,
          descripcion: result.descripcion,
          restringida: result.restringida);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canEdit = s.can(Permission.editarAlimentacion);

    // Filtros por nombre y por categoría.
    final q = _search.text.trim().toLowerCase();
    final recs = s.recommendations
        .where((r) => _cat == null || r.categoria == _cat)
        .toList();
    final filtrados = s.foods
        .where((f) =>
            (q.isEmpty || f.nombre.toLowerCase().contains(q)) &&
            (_cat == null || f.categoria == _cat))
        .toList();
    final restringidos = filtrados.where((f) => f.restringido).toList();
    final recomendados = filtrados.where((f) => !f.restringido).toList();

    return AppScaffold(
      title: s.user!.role.isCliente ? 'Mi alimentación' : 'Alimentación',
      showNav: true,
      tab: NavTab.alimentacion,
      // El catálogo solo lo modifica el administrador; lo que se comió lo
      // registran el cliente y el administrador.
      bottomAction: switch (_vista) {
        _Vista.recomendaciones when canEdit => PrimaryButton(
            label: 'Agregar recomendación',
            icon: Icons.add,
            onPressed: _addRecommendation,
          ),
        _Vista.alimentos when canEdit => PrimaryButton(
            label: 'Agregar alimento',
            icon: Icons.add,
            onPressed: _addFood,
          ),
        _Vista.historial when s.can(Permission.registrarAlimentos) =>
          PrimaryButton(
            label: s.user!.role.isCliente
                ? 'Registrar lo que comí'
                : 'Registrar lo que comió',
            icon: Icons.add,
            onPressed: _logFood,
          ),
        _ => null,
      },
      child: Column(
        children: [
          Row(
            children: [
              for (final v in _Vista.values) ...[
                if (v != _Vista.values.first) const SizedBox(width: 8),
                Expanded(
                  child: _TabButton(
                    label: v.label,
                    selected: v == _vista,
                    onTap: () => setState(() => _vista = v),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (_vista == _Vista.historial)
            _FoodHistory(logs: s.foodLogs)
          else ...[
            if (_vista == _Vista.alimentos) ...[
              IconTextField(
                controller: _search,
                icon: Icons.search,
                hint: 'Buscar alimento por nombre',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChipTile(
                  label: 'Todas',
                  selected: _cat == null,
                  onTap: () => setState(() => _cat = null),
                ),
                for (final c in foodCategories)
                  ChoiceChipTile(
                    label: c,
                    selected: _cat == c,
                    onTap: () => setState(() => _cat = c),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_vista == _Vista.recomendaciones) ...[
              for (final r in recs) ...[
                _RecommendationCard(
                  rec: r,
                  foods: s.foodsOf(r),
                  onRemove: canEdit ? () => _removeRecommendation(s, r) : null,
                ),
                const SizedBox(height: 12),
              ],
              if (recs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No hay recomendaciones en esta categoría.',
                      style: TextStyle(color: AppColors.muted)),
                ),
            ] else ...[
              _FoodSection(
                title: 'Alimentos restringidos',
                icon: Icons.cancel,
                color: AppColors.danger,
                bg: AppColors.dangerSoft,
                items: restringidos,
                onRemove: canEdit ? (f) => _removeFood(s, f) : null,
              ),
              const SizedBox(height: 18),
              _FoodSection(
                title: 'Platillos recomendados',
                icon: Icons.check_circle,
                color: AppColors.forest,
                bg: AppColors.sageSoft,
                items: recomendados,
                onRemove: canEdit ? (f) => _removeFood(s, f) : null,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Tarjeta de una recomendación: categoría, descripción, si es restringida
/// y los alimentos que le pertenecen (la relación).
class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard(
      {required this.rec, required this.foods, required this.onRemove});
  final FoodRecommendation rec;
  final List<FoodItem> foods;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = rec.restringida ? AppColors.danger : AppColors.forest;
    return SoftCard(
      borderColor: AppColors.sageLine,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(rec.restringida ? Icons.cancel : Icons.check_circle,
              color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rec.categoria,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                Text(rec.restringida ? 'Restringida' : 'Recomendada',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color)),
                const SizedBox(height: 4),
                Text(rec.descripcion, style: const TextStyle(fontSize: 14)),
                if (foods.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Alimentos: ${foods.map((f) => f.nombre).join(', ')}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.muted)),
                ],
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Quitar recomendación de ${rec.categoria}',
              icon: const Icon(Icons.delete_outline, color: AppColors.muted),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.forest : AppColors.ink)),
        ),
      ),
    );
  }
}

/// Historial de alimentos, agrupado por día (lo más reciente primero).
class _FoodHistory extends StatelessWidget {
  const _FoodHistory({required this.logs});
  final List<FoodLog> logs;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('Todavía no hay alimentos registrados.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted)),
        ),
      );
    }
    final children = <Widget>[];
    DateTime? lastDay;
    for (final l in logs) {
      if (lastDay == null || !isSameDay(lastDay, l.at)) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text('${relativeDay(l.at)} · ${shortDate(l.at)}',
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.muted)),
        ));
        lastDay = l.at;
      }
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                    color: AppColors.sageSoft, shape: BoxShape.circle),
                child: Icon(l.meal.icon, size: 20, color: AppColors.forest),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.nombre,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                        '${l.meal.label} · '
                        '${fmtTime(TimeOfDay.fromDateTime(l.at))}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                    if (l.restringido)
                      const Text('Alimento restringido: coméntalo con tu médico',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.danger)),
                  ],
                ),
              ),
              if (l.restringido)
                const Icon(Icons.warning_amber_rounded,
                    color: AppColors.danger),
            ],
          ),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

/// Diálogo para registrar lo que se comió: elegir la comida y tocar un
/// alimento sugerido (o escribir otro).
class _LogFoodDialog extends StatefulWidget {
  const _LogFoodDialog({required this.suggestions});
  final List<FoodItem> suggestions;

  @override
  State<_LogFoodDialog> createState() => _LogFoodDialogState();
}

class _LogFoodDialogState extends State<_LogFoodDialog> {
  final _name = TextEditingController();
  FoodMeal _meal = FoodMeal.desayuno;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Qué comió?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in FoodMeal.values)
                  ChoiceChipTile(
                    label: m.label,
                    selected: m == _meal,
                    onTap: () => setState(() => _meal = m),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            IconTextField(
              controller: _name,
              icon: Icons.restaurant,
              hint: 'Escribe lo que comió',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            const Text('O toca uno de la lista:',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in widget.suggestions)
                  ActionChip(
                    label: Text(f.nombre),
                    onPressed: () => setState(() {
                      _name.text = f.nombre;
                      _error = null;
                    }),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_name.text.trim().isEmpty) {
              setState(() => _error = 'Escribe o elige un alimento');
              return;
            }
            Navigator.pop(context, (nombre: _name.text, meal: _meal));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _FoodSection extends StatelessWidget {
  const _FoodSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.bg,
    required this.items,
    required this.onRemove,
  });
  final String title;
  final IconData icon;
  final Color color;
  final Color bg;
  final List<FoodItem> items;
  final void Function(FoodItem)? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.sageLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: bg,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sin elementos.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.sageLine),
            Padding(
              padding: EdgeInsets.fromLTRB(16, onRemove == null ? 14 : 4, 8,
                  onRemove == null ? 14 : 4),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].nombre,
                            style: const TextStyle(fontSize: 15)),
                        Text(
                            items[i].descripcion.isEmpty
                                ? items[i].categoria
                                : '${items[i].categoria} · ${items[i].descripcion}',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                        Text('Recomendación: ${items[i].recomendacion.descripcion}',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  if (onRemove != null)
                    IconButton(
                      tooltip: 'Quitar ${items[i].nombre}',
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.muted),
                      onPressed: () => onRemove!(items[i]),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddFoodDialog extends StatefulWidget {
  const _AddFoodDialog({required this.recommendations});
  final List<FoodRecommendation> recommendations;

  @override
  State<_AddFoodDialog> createState() => _AddFoodDialogState();
}

class _AddFoodDialogState extends State<_AddFoodDialog> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  late FoodRecommendation _rec = widget.recommendations.first;
  late String _categoria = _rec.categoria;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar alimento'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTextField(
              controller: _name,
              icon: Icons.restaurant,
              hint: 'Ej. Ensalada de nopales',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            IconTextField(
              controller: _desc,
              icon: Icons.notes,
              hint: 'Descripción (opcional)',
            ),
            const SizedBox(height: 14),
            const Text('Categoría',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in foodCategories)
                  ChoiceChipTile(
                    label: c,
                    selected: c == _categoria,
                    onTap: () => setState(() => _categoria = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('¿A qué recomendación pertenece?',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            for (final r in widget.recommendations)
              ListTile(
                contentPadding: EdgeInsets.zero,
                selected: identical(r, _rec),
                selectedColor: AppColors.forest,
                leading: Icon(r.restringida ? Icons.cancel : Icons.check_circle,
                    color: r.restringida ? AppColors.danger : AppColors.forest),
                title: Text('${r.categoria} · '
                    '${r.restringida ? 'Restringida' : 'Recomendada'}'),
                subtitle: Text(r.descripcion),
                trailing: identical(r, _rec)
                    ? const Icon(Icons.check, color: AppColors.forest)
                    : null,
                onTap: () => setState(() {
                  _rec = r;
                  _categoria = r.categoria;
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_name.text.trim().isEmpty) {
              setState(() => _error = 'Escribe el nombre');
              return;
            }
            Navigator.pop(context, (
              nombre: _name.text,
              recomendacion: _rec,
              categoria: _categoria,
              descripcion: _desc.text,
            ));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _AddRecommendationDialog extends StatefulWidget {
  const _AddRecommendationDialog();

  @override
  State<_AddRecommendationDialog> createState() =>
      _AddRecommendationDialogState();
}

class _AddRecommendationDialogState extends State<_AddRecommendationDialog> {
  final _desc = TextEditingController();
  String _categoria = foodCategories.first;
  bool _restringida = false;
  String? _error;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar recomendación'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Categoría',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in foodCategories)
                  ChoiceChipTile(
                    label: c,
                    selected: c == _categoria,
                    onTap: () => setState(() => _categoria = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            IconTextField(
              controller: _desc,
              icon: Icons.notes,
              hint: 'Ej. Evita el exceso de azúcar',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChipTile(
                  label: 'Recomendada',
                  selected: !_restringida,
                  onTap: () => setState(() => _restringida = false),
                ),
                ChoiceChipTile(
                  label: 'Restringida',
                  selected: _restringida,
                  onTap: () => setState(() => _restringida = true),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
          onPressed: () {
            if (_desc.text.trim().isEmpty) {
              setState(() => _error = 'Escribe la descripción');
              return;
            }
            Navigator.pop(context, (
              categoria: _categoria,
              descripcion: _desc.text,
              restringida: _restringida,
            ));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
'@

Escribir 'lib\widgets\role_dashboard.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import 'cards.dart';
import 'emergency_button.dart';
import 'form_fields.dart';
import 'trend_chart.dart';

/// Contenido propio de cada dashboard según el rol del usuario.
/// - Cliente: sin resumen extra (el menú es el del diseño).
/// - Operador: situación actual del cliente que acompaña.
/// - Administrador: indicadores clínicos de los últimos 7 días.
class RoleDashboard extends StatelessWidget {
  const RoleDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final role = AppScope.of(context).user!.role;
    switch (role) {
      case UserRole.cliente:
        // El cliente ve su botón de emergencia.
        return const EmergencyButton();
      case UserRole.operador:
        return const _OperadorSection();
      case UserRole.administrador:
        return const _AdministradorSection();
    }
  }
}

/// Resto del dashboard (para todos los roles): accesos rápidos, próximas
/// tomas, recordatorios de hoy con su estado y el mensaje motivacional.
class DashboardExtras extends StatelessWidget {
  const DashboardExtras({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final proximas = s.meds.where((m) => m.pending).take(3).toList();
    final hoy = s.reminders.where((r) => r.active && r.isToday).take(4).toList();

    Widget quick(IconData icon, String label, String route) => Expanded(
          child: SoftCard(
            onTap: () => Navigator.pushNamed(context, route),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              children: [
                Icon(icon, color: AppColors.forest),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        );

    final accesos = <Widget>[
      if (s.can(Permission.registrarGlucosa))
        quick(Icons.water_drop_outlined, 'Registrar glucosa', Routes.glucosa),
      if (s.can(Permission.marcarToma))
        quick(Icons.medication_outlined, 'Registrar toma', Routes.medicamentos),
      if (s.can(Permission.administrarRecordatorios))
        quick(Icons.add_alert_outlined, 'Crear recordatorio',
            Routes.agregarRecordatorio),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (accesos.isNotEmpty) ...[
          const _SectionTitle('Accesos rápidos'),
          Row(children: [
            for (var i = 0; i < accesos.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              accesos[i],
            ],
          ]),
          const SizedBox(height: 20),
        ],
        if (s.can(Permission.verHistorial)) ...[
          const _SectionTitle('Tendencia de los últimos 7 días'),
          SoftCard(
            onTap: () => Navigator.pushNamed(context, Routes.historial),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            child: s.lastWeekReadings.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text('Todavía no hay registros esta semana.',
                          style: TextStyle(color: AppColors.muted)),
                    ),
                  )
                : GlucoseTrendChart(data: s.dailyAverages, limit: s.targetMax),
          ),
          const SizedBox(height: 20),
        ],
        if (s.can(Permission.verMedicamentos)) ...[
          const _SectionTitle('Próximas tomas'),
          if (proximas.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('No hay tomas pendientes hoy.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (final m in proximas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.medication_outlined,
                        color: AppColors.forest),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('${m.name} · ${m.detail}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Text(fmtTime(m.time),
                        style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
        if (s.can(Permission.verRecordatorios)) ...[
          const _SectionTitle('Recordatorios de hoy'),
          if (hoy.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('No hay recordatorios para hoy.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (final r in hoy)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(r.kind.icon, color: AppColors.forest),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(r.title,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              decoration: r.completed
                                  ? TextDecoration.lineThrough
                                  : null)),
                    ),
                    Text(r.completed ? 'Completado' : fmtTime(r.time),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: r.completed
                                ? AppColors.forest
                                : AppColors.muted)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
        if (s.can(Permission.verMotivacion)) ...[
          SoftCard(
            color: AppColors.sageSoft,
            borderColor: AppColors.sageLine,
            onTap: () => Navigator.pushNamed(context, Routes.motivacion),
            child: Row(
              children: [
                const Icon(Icons.favorite, color: AppColors.danger),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.message,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

/// Selector de a quién se está viendo, para operadores y administradores que
/// acompañan a más de una persona. Con una sola persona no se muestra.
class PatientSwitcher extends StatelessWidget {
  const PatientSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final list = s.patients;
    if (s.user!.role.isCliente || list.length < 2) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Estás viendo a:',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in list)
                ChoiceChipTile(
                  label: p.nombre,
                  selected: p.id == s.user!.dataOwnerId,
                  onTap: () => s.selectPatient(p.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon, {this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color ?? AppColors.forest),
            const SizedBox(height: 6),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forestDark)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
      );
}

// ───────── Operador ─────────

class _OperadorSection extends StatelessWidget {
  const _OperadorSection();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final last = s.lastReading;
    final pendientes = s.pendingCount;
    final hoy = s.reminders.where((r) => r.active && r.isToday).length;
    final fuera = last != null && last.outOfRange;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PatientSwitcher(),
        _SectionTitle('Cómo está ${s.patient?.firstName ?? 'el cliente'} hoy'),
        if (fuera)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ErrorBanner(
                'Aviso informativo: la última glucosa está fuera del rango '
                '(${last.targetMin}–${last.targetMax} ${last.unit}). '
                'No sustituye la atención médica.'),
          ),
        Row(
          children: [
            _Metric(
              'Última glucosa',
              last == null ? '—' : '${last.value}',
              Icons.water_drop_outlined,
              color: fuera ? AppColors.danger : null,
            ),
            const SizedBox(width: 10),
            _Metric('Tomas pendientes', '$pendientes',
                Icons.medication_outlined,
                color: pendientes > 0 ? AppColors.amber : null),
            const SizedBox(width: 10),
            _Metric('Recordatorios hoy', '$hoy', Icons.schedule),
          ],
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ───────── Administrador ─────────

class _AdministradorSection extends StatelessWidget {
  const _AdministradorSection();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final week = s.lastWeekReadings;
    final n = week.length;
    final avg = n == 0
        ? '—'
        : '${(week.map((r) => r.value).reduce((a, b) => a + b) / n).round()}';
    final enRango =
        week.where((r) => !r.outOfRange).length;
    final pct = n == 0 ? '—' : '${(enRango * 100 / n).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PatientSwitcher(),
        _SectionTitle('Indicadores de 7 días de ${s.patient?.firstName ?? 'el cliente'}'),
        Row(
          children: [
            _Metric('Promedio mg/dL', avg, Icons.trending_flat),
            const SizedBox(width: 10),
            _Metric('En rango', pct, Icons.verified_outlined),
            const SizedBox(width: 10),
            _Metric('Lecturas', '$n', Icons.list_alt),
          ],
        ),
        const SizedBox(height: 10),
        SoftCard(
          onTap: () => Navigator.pushNamed(context, Routes.historial),
          child: Row(
            children: [
              const Icon(Icons.show_chart, color: AppColors.forest),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Medicamentos activos: ${s.meds.length} · '
                  'toca para ver el historial completo',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
'@

Escribir 'lib\widgets\emergency_button.dart' @'
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../routes.dart';
import '../state.dart';
import '../theme.dart';

/// Botón grande para llamar al familiar del cliente con un solo toque.
/// Abre el marcador del teléfono con el número ya escrito.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({super.key});

  Future<void> _call(BuildContext context, String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el teléfono')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = AppScope.of(context).user!.telefonoEmergencia.trim();

    // Sin teléfono guardado: invita a agregarlo.
    if (phone.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.pushNamed(context, Routes.perfil),
          icon: const Icon(Icons.phone_outlined),
          label: const Text('Agregar teléfono de emergencia'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FilledButton.icon(
        onPressed: () => _call(context, phone),
        icon: const Icon(Icons.phone_in_talk, size: 28),
        label: const Text(
          'Llamar a mi familiar',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(64),
          backgroundColor: AppColors.danger,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}
'@

Escribir 'android\app\src\main\AndroidManifest.xml' @'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <!-- Internet (Supabase) y notificaciones -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>

    <application
        android:label="vida_en_balance"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:taskAffinity=""
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize">
            <meta-data
              android:name="io.flutter.embedding.android.NormalTheme"
              android:resource="@style/NormalTheme"
              />
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>

        <!-- Notificaciones programadas de los recordatorios -->
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <!-- Vuelve a programarlas si el teléfono se reinicia -->
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>

        <!-- Don't delete the meta-data below.
             This is used by the Flutter tool to generate GeneratedPluginRegistrant.java -->
        <meta-data
            android:name="flutterEmbedding"
            android:value="2" />
    </application>
    <queries>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT"/>
            <data android:mimeType="text/plain"/>
        </intent>
        <!-- Botón de emergencia: abrir el marcador del teléfono -->
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="tel"/>
        </intent>
    </queries>
</manifest>
'@

Write-Host ''
Write-Host 'Listo. Ahora ejecuta:  flutter pub add url_launcher  y luego  flutter run' -ForegroundColor Cyan
