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
  // Aumentos moderados: más legible sin salirse de una app normal.
  normal('Normal', 1.0),
  grande('Grande', 1.1),
  muyGrande('Muy grande', 1.2);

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
