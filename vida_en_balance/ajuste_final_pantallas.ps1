# Vida en Balance: menu, ventanas emergentes y textos ajustados en toda la app
# (incluye todos los cambios anteriores).
# Ejecutar desde la carpeta del proyecto (donde esta pubspec.yaml):
#   powershell -ExecutionPolicy Bypass -File .\ajuste_final_pantallas.ps1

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






Escribir 'lib\main.dart' @'
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'notifications.dart';
import 'routes.dart';
import 'state.dart';
import 'supabase_config.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 1) Conexión con la base de datos.
  await Supabase.initialize(
      url: supabaseUrl, publishableKey: supabasePublishableKey);
  // 2) Notificaciones locales de los recordatorios.
  await Notificaciones.init();
  runApp(const VidaEnBalanceApp());
}

/// Permite mostrar avisos (SnackBar) desde cualquier parte de la app.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Invierte brillo y conserva el color (equivale a invert + hue-rotate 180°).
const _darkFilter = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0, //
]);

class VidaEnBalanceApp extends StatefulWidget {
  const VidaEnBalanceApp({super.key});

  @override
  State<VidaEnBalanceApp> createState() => _VidaEnBalanceAppState();
}

class _VidaEnBalanceAppState extends State<VidaEnBalanceApp> {
  final _state = AppState();

  @override
  void initState() {
    super.initState();
    // Si falla un guardado en Supabase, se avisa en pantalla.
    _state.onError = (msg) => messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Vida en Balance',
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // Aplica el «Tamaño del texto» de Ajustes a toda la app.
        builder: (context, child) {
          final state = AppScope.of(context);
          // En pantallas angostas el aumento se reduce un poco para que la
          // letra grande nunca se salga de los límites de la pantalla.
          final ancho = MediaQuery.sizeOf(context).width;
          final ajuste = ancho < 380 ? ancho / 380 : 1.0;
          final scale = (state.textSize.scale * ajuste).clamp(1.0, 1.2).toDouble();
          Widget app = MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            // Los íconos crecen en la misma proporción que el texto.
            child: IconTheme.merge(
              data: IconThemeData(size: 24 * scale),
              child: child!,
            ),
          );
          // Tema oscuro: se invierte la luminosidad de toda la app
          // conservando los tonos (solución simple, sin duplicar colores).
          if (state.theme == ThemeOption.oscuro) {
            app = ColorFiltered(colorFilter: _darkFilter, child: app);
          }
          return app;
        },
        initialRoute: Routes.splash,
        onGenerateRoute: buildRouter(_state),
      ),
    );
  }
}
'@

Escribir 'lib\theme.dart' @'
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const bg = Color(0xFFFDFCF7);
  static const forest = Color(0xFF3B6B2A);
  static const forestDark = Color(0xFF263A1B);
  static const sage = Color(0xFF9DB27A);
  static const sageSoft = Color(0xFFEAF0DD);
  static const sageLine = Color(0xFFD3DBC1);
  static const ink = Color(0xFF2B2F26);
  static const muted = Color(0xFF6B7062);
  static const amber = Color(0xFFB8741A);
  static const amberSoft = Color(0xFFFBEFC9);
  static const danger = Color(0xFFC0392B);
  static const dangerSoft = Color(0xFFFBE9E7);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: GoogleFonts.loraTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    // Los botones tienen un alto MÍNIMO (no fijo): si el texto crece,
    // el botón crece con él y nada se corta.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    // Ventanas emergentes: casi a lo ancho de la pantalla para que el texto
    // tenga espacio aunque la letra sea grande.
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: GoogleFonts.lora(
          fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink),
      contentTextStyle: GoogleFonts.lora(fontSize: 16, color: AppColors.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bg,
      showDragHandle: true,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.forest
            : AppColors.sageLine,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// Escala un tamaño (ícono, caja) igual que el texto, para que todo crezca
/// parejo cuando se elige «Texto grande» o «Muy grande».
double scaled(BuildContext context, double size) =>
    MediaQuery.textScalerOf(context).scale(size);

/// `true` con letra «Grande» o «Muy grande»: las filas de 2–3 tarjetas se
/// acomodan una debajo de otra para que nada se apriete ni se corte.
bool usarLista(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.05;

/// Tipografía manuscrita usada en títulos de marca («Glucosa Registrada»).
TextStyle scriptStyle(double size, {Color color = AppColors.forest}) =>
    GoogleFonts.dancingScript(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color,
    );
'@

Escribir 'lib\voz.dart' @'
import 'package:flutter_tts/flutter_tts.dart';

/// Lectura en voz alta (asistente de voz) en español.
class Voz {
  static final _tts = FlutterTts();
  static bool _listo = false;

  static Future<void> _preparar() async {
    if (_listo) return;
    await _tts.setLanguage('es-MX');
    await _tts.setSpeechRate(0.45); // un poco más lento que lo normal
    await _tts.setVolume(1.0);
    _listo = true;
  }

  /// Lee el texto en voz alta (si ya estaba hablando, empieza de nuevo).
  static Future<void> decir(String texto) async {
    try {
      await _preparar();
      await _tts.stop();
      await _tts.speak(texto);
    } catch (_) {
      // Si el teléfono no tiene voz instalada, simplemente no habla.
    }
  }

  static Future<void> parar() => _tts.stop();
}
'@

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

  /// Texto que lee en voz alta el botón «Escuchar resumen» del inicio.
  String resumenEnVoz() {
    final u = user;
    final p = patient;
    if (u == null || p == null) return '';
    final propio = u.role.isCliente;
    final b = StringBuffer(
        propio ? 'Hola ${u.firstName}. ' : 'Resumen de ${p.firstName}. ');

    final r = lastReading;
    if (r == null) {
      b.write('Todavía no hay registros de glucosa. ');
    } else {
      final estado = r.isHigh
          ? 'por encima del rango'
          : r.isLow
              ? 'por debajo del rango'
              : 'dentro del rango';
      b.write('${propio ? 'Tu' : 'Su'} última glucosa fue de ${r.value} '
          'miligramos por decilitro, $estado. ');
    }

    final pendientes = meds.where((m) => m.pending).toList();
    if (pendientes.isEmpty) {
      b.write('No hay medicamentos pendientes hoy. ');
    } else {
      b.write('Medicamentos pendientes hoy: ');
      b.write(pendientes
          .map((m) => '${m.name}, a las ${fmtTime(m.time)}')
          .join('; '));
      b.write('. ');
    }

    final hoy = reminders
        .where((x) => x.active && x.isToday && !x.completed)
        .toList();
    if (hoy.isNotEmpty) {
      final x = hoy.first;
      b.write('Próximo recordatorio: ${x.title}, a las ${fmtTime(x.time)}.');
    }
    return b.toString();
  }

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
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(option.label,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ),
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
    final d = await pickBirthDate(context, _birth);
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
  // Nombres cortos para que quepan completos aunque la letra sea grande.
  recomendaciones('Consejos'),
  alimentos('Alimentos'),
  historial('Lo que comí');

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
                hint: 'Buscar alimento',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
            ],
            // Categorías en una sola fila que se desliza hacia los lados,
            // para que no ocupen media pantalla con letra grande.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChipTile(
                    label: 'Todas',
                    selected: _cat == null,
                    onTap: () => setState(() => _cat = null),
                  ),
                  for (final c in foodCategories) ...[
                    const SizedBox(width: 8),
                    ChoiceChipTile(
                      label: c,
                      selected: _cat == c,
                      onTap: () => setState(() => _cat = c),
                    ),
                  ],
                ],
              ),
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
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 2 : 1,
            ),
          ),
          // Se ajusta al ancho: la palabra nunca se parte a la mitad.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.forest : AppColors.ink)),
          ),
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
              hint: 'Escribe aquí',
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            const Text('O toca uno de la lista:',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 8),
            // Cada alimento a lo ancho: el nombre se lee completo.
            for (final f in widget.suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SoftCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  color: _name.text == f.nombre
                      ? AppColors.sageSoft
                      : Colors.white,
                  borderColor: _name.text == f.nombre
                      ? AppColors.forest
                      : AppColors.sageLine,
                  onTap: () => setState(() {
                    _name.text = f.nombre;
                    _error = null;
                  }),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(f.nombre,
                            style: const TextStyle(fontSize: 15)),
                      ),
                      if (_name.text == f.nombre)
                        const Icon(Icons.check_circle,
                            color: AppColors.forest),
                    ],
                  ),
                ),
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
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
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

Escribir 'lib\views\historial_view.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// 05 · Historial
///
/// Vista de solo lectura del cliente cuyos datos se están viendo: junta sus
/// glucosas y sus tomas de medicamento en orden cronológico. No tiene datos
/// propios; los registros se agregan desde Glucosa y Medicamentos.
class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  HistoryFilter _filter = HistoryFilter.todo;
  DateTime? _day; // filtro por fecha (null = todas)
  GlucoseMoment? _moment; // filtro por momento (solo glucosa)

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await pickSimpleDate(
      context,
      initial: _day ?? now,
      first: DateTime(2000),
      last: now,
    );
    if (d != null) setState(() => _day = d);
  }

  void _showDetail(HistoryEntry e) {
    final s = AppScope.of(context);
    final r = e.reading;
    final i = e.intake;
    final rows = <(String, String)>[
      if (r != null) ...[
        ('Valor', '${r.value} ${r.unit}'),
        ('Momento', r.moment.label),
        ('Fecha y hora', fmtDateTime(r.at)),
        ('Rango objetivo', '${r.targetMin}–${r.targetMax} ${r.unit}'),
        (
          'Estado',
          r.isLow
              ? 'Por debajo del rango'
              : r.isHigh
                  ? 'Por encima del rango'
                  : 'Dentro del rango'
        ),
        ('Observaciones', r.notes.isEmpty ? '—' : r.notes),
      ],
      if (i != null) ...[
        ('Medicamento', i.medicationName),
        ('Estado', i.taken ? 'Tomado' : 'No tomado'),
        ('Fecha y hora', fmtDateTime(i.at)),
      ],
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r != null ? 'Registro de glucosa' : 'Toma de medicamento',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: scaled(context, 130),
                          child: Text(row.$1,
                              style: const TextStyle(color: AppColors.muted))),
                      Expanded(
                          child: Text(row.$2,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700))),
                    ],
                  ),
                ),
              if (r != null && r.outOfRange) ...[
                const SizedBox(height: 8),
                const Text(
                    'Aviso informativo: no es un diagnóstico ni sustituye la '
                    'atención de un profesional de salud.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
              if (r != null && s.can(Permission.registrarGlucosa)) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(context, Routes.glucosa,
                          arguments: r);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Corregir este registro'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final entries = s.history(_filter, _day, _moment).take(30).toList();
    final week = s.lastWeekReadings;
    final values = week.map((r) => r.value).toList();

    final avg = values.isEmpty
        ? null
        : (values.reduce((a, b) => a + b) / values.length).round();
    final min = values.isEmpty ? null : values.reduce((a, b) => a < b ? a : b);
    final max = values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);

    return AppScaffold(
      title: 'Historial',
      showNav: true,
      tab: NavTab.historial,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Resumen de 7 días (mg/dL)',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted)),
          const SizedBox(height: 10),
          Row(
            children: [
              _Stat('Promedio', avg, Icons.trending_flat),
              const SizedBox(width: 10),
              _Stat('Mínimo', min, Icons.arrow_downward),
              const SizedBox(width: 10),
              _Stat('Máximo', max, Icons.arrow_upward),
            ],
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            child: GlucoseTrendChart(data: s.dailyAverages, limit: s.targetMax),
          ),
          const FieldLabel('Registros y tomas'),
          ChipRow(
            children: [
              for (final f in HistoryFilter.values)
                ChoiceChipTile(
                  label: f.label,
                  selected: f == _filter,
                  onTap: () => setState(() {
                    _filter = f;
                    if (f != HistoryFilter.glucosa) _moment = null;
                  }),
                ),
            ],
          ),
          if (_filter == HistoryFilter.glucosa) ...[
            const SizedBox(height: 10),
            ChipRow(
              children: [
                ChoiceChipTile(
                  label: 'Todos los momentos',
                  selected: _moment == null,
                  onTap: () => setState(() => _moment = null),
                ),
                for (final m in GlucoseMoment.values)
                  ChoiceChipTile(
                    label: m.label,
                    selected: _moment == m,
                    onTap: () => setState(() => _moment = m),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PickerField(
                  icon: Icons.event_outlined,
                  text: _day == null
                      ? 'Todas las fechas'
                      : '${relativeDay(_day!)}, ${shortDate(_day!)}',
                  onTap: _pickDay,
                ),
              ),
              if (_day != null)
                IconButton(
                  tooltip: 'Quitar filtro de fecha',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _day = null),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final e in entries) ...[
            e.reading != null
                ? _ReadingTile(e.reading!, onTap: () => _showDetail(e))
                : _IntakeTile(e.intake!, onTap: () => _showDetail(e)),
            const SizedBox(height: 10),
          ],
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Todavía no hay registros.',
                    style: TextStyle(color: AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon);
  final String label;
  final int? value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SoftCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: AppColors.muted),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.muted)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(value?.toString() ?? '—',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forestDark)),
          ],
        ),
      ),
    );
  }
}

class _ReadingTile extends StatelessWidget {
  const _ReadingTile(this.r, {this.onTap});
  final GlucoseReading r;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: AppColors.sageSoft, shape: BoxShape.circle),
            child: Icon(r.moment.icon, size: 20, color: AppColors.forest),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r.value} ${r.unit}',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: r.outOfRange ? AppColors.amber : null)),
                Text(r.moment.label,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(relativeDay(r.at),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
              Text(fmtTime(TimeOfDay.fromDateTime(r.at)),
                  style:
                      const TextStyle(fontSize: 11, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}


class _IntakeTile extends StatelessWidget {
  const _IntakeTile(this.i, {this.onTap});
  final MedicationIntake i;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: AppColors.sageSoft, shape: BoxShape.circle),
            child: Icon(
                i.taken ? Icons.check_circle_outline : Icons.cancel_outlined,
                size: 20,
                color: i.taken ? AppColors.forest : AppColors.danger),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.medicationName,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                Text(i.taken ? 'Tomado' : 'No tomado',
                    style: TextStyle(
                        fontSize: 12,
                        color: i.taken ? AppColors.muted : AppColors.danger)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(relativeDay(i.at),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
              Text(fmtTime(TimeOfDay.fromDateTime(i.at)),
                  style:
                      const TextStyle(fontSize: 11, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
'@

Escribir 'lib\views\registro_view.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

const _sexOptions = ['Femenino', 'Masculino', 'Otro'];

/// Crear cuenta: elige el tipo de usuario y completa el perfil.
class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  UserRole _role = UserRole.cliente;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _goal = TextEditingController();
  final _code = TextEditingController();
  DateTime? _birth;
  String _sex = '';
  TextSizeOption _textSize = TextSizeOption.grande;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _goal.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _pickBirth() async {
    final d = await pickBirthDate(context, _birth);
    if (d != null) setState(() => _birth = d);
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await AppScope.of(context).register(
      nombre: _name.text,
      correo: _email.text,
      password: _pass.text,
      role: _role,
      fechaNacimiento: _birth,
      sexo: _sex,
      objetivo: _goal.text,
      linkCode: _code.text,
      textSize: _textSize,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    Navigator.pushNamedAndRemoveUntil(context, Routes.menu, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Crear cuenta',
      bottomAction: PrimaryButton(
        label: _busy ? 'Creando…' : 'Crear cuenta',
        icon: Icons.check,
        onPressed: _busy ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('¿Cómo vas a usar la app?'),
          for (final r in UserRole.values) ...[
            _RoleCard(
              role: r,
              selected: r == _role,
              onTap: () => setState(() => _role = r),
            ),
            const SizedBox(height: 10),
          ],
          const FieldLabel('Nombre'),
          IconTextField(
            controller: _name,
            icon: Icons.person_outline,
            hint: 'Tu nombre completo',
            textCapitalization: TextCapitalization.words,
          ),
          const FieldLabel('Correo'),
          IconTextField(
            controller: _email,
            icon: Icons.mail_outline,
            hint: 'nombre@correo.com',
            keyboardType: TextInputType.emailAddress,
            textCapitalization: TextCapitalization.none,
          ),
          const FieldLabel('Contraseña'),
          IconTextField(
            controller: _pass,
            icon: Icons.lock_outline,
            obscureText: _obscure,
            textCapitalization: TextCapitalization.none,
            suffix: IconButton(
              tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
              icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility,
                  size: 20),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6, left: 4),
            child: Text('Mínimo 8 caracteres, con letras y números.',
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ),
          const FieldLabel('Fecha de nacimiento (opcional)'),
          PickerField(
            icon: Icons.cake_outlined,
            text: _birth == null ? 'Elegir fecha' : fmtFullDate(_birth!),
            onTap: _pickBirth,
          ),
          const FieldLabel('Sexo (opcional)'),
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
          if (_role.isCliente) ...[
            const FieldLabel('Tu objetivo (opcional)'),
            IconTextField(
              controller: _goal,
              icon: Icons.flag_outlined,
              hint: 'Ej. Mantener mi glucosa en rango',
            ),
          ] else ...[
            const FieldLabel('Código de vinculación'),
            IconTextField(
              controller: _code,
              icon: Icons.link,
              hint: 'VIDA-XXXXX',
              textCapitalization: TextCapitalization.characters,
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Text(
                  'Pídeselo al cliente: lo encuentra en Ajustes. '
                  'Sin código no se puede acceder a sus datos.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ),
          ],
          const FieldLabel('Tamaño del texto (puedes cambiarlo en Ajustes)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in TextSizeOption.values)
                ChoiceChipTile(
                  label: o.label,
                  selected: _textSize == o,
                  onTap: () => setState(() => _textSize = o),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            ErrorBanner(_error!),
          ],
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard(
      {required this.role, required this.selected, required this.onTap});
  final UserRole role;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(role.icon,
                  size: 26,
                  color: selected ? AppColors.forest : AppColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(role.label,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(role.description,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle, color: AppColors.forest),
            ],
          ),
        ),
      ),
    );
  }
}
'@

Escribir 'lib\views\recordatorios_view.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../voz.dart';
import '../widgets/widgets.dart';

enum _RemFilter {
  todos('Todos'),
  hoy('Hoy'),
  pendientes('Pendientes'),
  completados('Completados'),
  apagados('Apagados');

  const _RemFilter(this.label);
  final String label;
}

/// Marca un recordatorio como completado. Si es de medicamento, ofrece
/// registrar la toma de uno de los medicamentos pendientes.
Future<void> completeReminderFlow(BuildContext context, Reminder r) async {
  final s = AppScope.of(context);
  s.completeReminder(r, true);
  if (r.kind != ReminderKind.medicamento || !s.can(Permission.marcarToma)) {
    return;
  }
  // Recordatorio vinculado a un medicamento: se registra su toma directo.
  final linked = r.medicationId == null ? null : s.medById(r.medicationId!);
  if (linked != null) {
    if (!linked.pending) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('¿Ya tomaste ${linked.name}?'),
        content: Text('${linked.detail} · ${fmtTime(linked.time)}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Todavía no')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sí, la tomé')),
        ],
      ),
    );
    if (ok == true) s.takeMed(linked);
    return;
  }
  final pending = s.meds.where((m) => m.pending).toList();
  if (pending.isEmpty) return;
  final chosen = await showDialog<Medication>(
    context: context,
    builder: (_) => SimpleDialog(
      title: const Text('¿Quieres registrar la toma?'),
      children: [
        for (final m in pending)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, m),
            child: Text('${m.name} · ${fmtTime(m.time)}',
                style: const TextStyle(fontSize: 16)),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ahora no',
              style: TextStyle(fontSize: 16, color: AppColors.muted)),
        ),
      ],
    ),
  );
  if (chosen != null) s.takeMed(chosen);
}

/// 10 · Recordatorios
class RecordatoriosScreen extends StatefulWidget {
  const RecordatoriosScreen({super.key});

  @override
  State<RecordatoriosScreen> createState() => _RecordatoriosScreenState();
}

class _RecordatoriosScreenState extends State<RecordatoriosScreen> {
  _RemFilter _filter = _RemFilter.todos;

  bool _match(Reminder r) {
    switch (_filter) {
      case _RemFilter.todos:
        return true;
      case _RemFilter.hoy:
        return r.isToday;
      case _RemFilter.pendientes:
        return r.active && !r.completed;
      case _RemFilter.completados:
        return r.completed;
      case _RemFilter.apagados:
        return !r.active;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final shown = s.reminders.where(_match).toList();
    final hoy = shown.where((r) => r.isToday).toList();
    final proximos = shown.where((r) => !r.isToday).toList();

    return AppScaffold(
      title: 'Recordatorios',
      showNav: true,
      tab: NavTab.inicio,
      bottomAction: s.can(Permission.administrarRecordatorios)
          ? PrimaryButton(
              label: 'Agregar recordatorio',
              icon: Icons.add,
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.agregarRecordatorio),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _RemFilter.values)
                ChoiceChipTile(
                  label: f.label,
                  selected: f == _filter,
                  onTap: () => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (hoy.isNotEmpty) ...[
            const _Badge('Hoy', AppColors.sageSoft, AppColors.forest),
            const SizedBox(height: 10),
            for (final r in hoy) _ReminderTile(r),
          ],
          if (proximos.isNotEmpty) ...[
            const SizedBox(height: 8),
            const _Badge('Próximos', AppColors.amberSoft, AppColors.amber),
            const SizedBox(height: 10),
            for (final r in proximos) _ReminderTile(r),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                    s.reminders.isEmpty
                        ? 'No tienes recordatorios.'
                        : 'No hay recordatorios en este filtro.',
                    style: const TextStyle(color: AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      );
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile(this.r);
  final Reminder r;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canManage = s.can(Permission.administrarRecordatorios);
    final estado = r.completed
        ? 'Completado'
        : r.active
            ? 'Pendiente'
            : 'Apagado';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: scaled(context, 62),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.sageSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Icon(r.kind.icon,
                          size: scaled(context, 22), color: AppColors.forest),
                      const SizedBox(height: 4),
                      Text(fmtTime(r.time),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.title,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              decoration: r.completed
                                  ? TextDecoration.lineThrough
                                  : null)),
                      Text('${r.kind.label} · ${r.subtitle}',
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.muted)),
                      Text(estado,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: r.completed
                                  ? AppColors.forest
                                  : r.active
                                      ? AppColors.amber
                                      : AppColors.muted)),
                    ],
                  ),
                ),
                // Asistente de voz: lee este recordatorio.
                IconButton(
                  tooltip: 'Escuchar',
                  icon: Icon(Icons.volume_up_rounded,
                      size: scaled(context, 26), color: AppColors.forest),
                  onPressed: () => Voz.decir(
                      'Recordatorio: ${r.title}. ${r.kind.label}, '
                      '${r.subtitle}. Estado: $estado.'),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: r.active,
                      // Sin permiso el interruptor queda deshabilitado.
                      onChanged: canManage ? (v) => s.toggleReminder(r, v) : null,
                    ),
                    Text(r.active ? 'Activo' : 'Apagado',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color:
                                r.active ? AppColors.forest : AppColors.muted)),
                  ],
                ),
              ],
            ),
            if (canManage) ...[
              const Divider(height: 16, color: AppColors.sageLine),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.pushNamed(
                        context, Routes.agregarRecordatorio,
                        arguments: r),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                  TextButton.icon(
                    onPressed: () => r.completed
                        ? s.completeReminder(r, false)
                        : completeReminderFlow(context, r),
                    icon: Icon(
                        r.completed ? Icons.undo : Icons.check_circle_outline,
                        size: 18),
                    label: Text(r.completed ? 'Deshacer' : 'Completar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 11 · Agregar recordatorio
class AgregarRecordatorioScreen extends StatefulWidget {
  const AgregarRecordatorioScreen({super.key, this.editing});

  /// Si se pasa, la pantalla edita ese recordatorio en lugar de crear uno.
  final Reminder? editing;

  @override
  State<AgregarRecordatorioScreen> createState() =>
      _AgregarRecordatorioScreenState();
}

class _AgregarRecordatorioScreenState extends State<AgregarRecordatorioScreen> {
  late ReminderKind _kind = widget.editing?.kind ?? ReminderKind.cita;
  late final TextEditingController _title = TextEditingController(
      text: widget.editing?.title ?? _kind.defaultTitle);
  late bool _titleEdited = widget.editing != null;
  late DateTime _date = widget.editing?.date ?? DateTime.now();
  late TimeOfDay _time =
      widget.editing?.time ?? const TimeOfDay(hour: 10, minute: 0);
  late bool _daily = widget.editing?.daily ?? false;
  late String? _medId = widget.editing?.medicationId;
  String? _medError;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await pickSimpleDate(
      context,
      initial: _date,
      first: _date.isBefore(now) ? dateOnly(_date) : dateOnly(now),
      last: now.add(const Duration(days: 365 * 2)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await pickSimpleTime(context, _time);
    if (t != null) setState(() => _time = t);
  }

  void _save() {
    final state0 = AppScope.of(context);
    if (_kind == ReminderKind.medicamento &&
        _medId == null &&
        state0.activeMeds.isNotEmpty) {
      setState(() => _medError = 'Elige el medicamento');
      return;
    }
    final title = _title.text.trim().isEmpty
        ? _kind.defaultTitle
        : _title.text.trim();
    final state = AppScope.of(context);
    final editing = widget.editing;
    // Un recordatorio diario de un medicamento sigue los días del medicamento.
    final med = (_kind == ReminderKind.medicamento && _medId != null)
        ? state.medById(_medId!)
        : null;
    final Set<int>? weekdays =
        (_daily && med != null && med.days.length < 7) ? {...med.days} : null;
    if (editing != null) {
      editing.weekdays = weekdays;
      state.updateReminder(editing,
          kind: _kind,
          title: title,
          time: _time,
          date: _date,
          daily: _daily,
          medicationId: _medId);
    } else {
      state.addReminder(Reminder(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        kind: _kind,
        title: title,
        time: _time,
        date: _date,
        daily: _daily,
        medicationId: _kind == ReminderKind.medicamento ? _medId : null,
        weekdays: weekdays,
      ));
    }
    Navigator.pop(context); // vuelve a Recordatorios
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.editing == null ? 'Agregar recordatorio' : 'Editar recordatorio',
      bottomAction: PrimaryButton(
        label: widget.editing == null ? 'Guardar recordatorio' : 'Guardar cambios',
        icon: Icons.check,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('¿Qué quieres recordar?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in ReminderKind.values)
                ChoiceChipTile(
                  label: k.label,
                  selected: k == _kind,
                  onTap: () => setState(() {
                    _kind = k;
                    if (k != ReminderKind.medicamento) _medId = null;
                    if (!_titleEdited) _title.text = k.defaultTitle;
                  }),
                ),
            ],
          ),
          if (_kind == ReminderKind.medicamento) ...[
            const FieldLabel('¿De qué medicamento?'),
            if (AppScope.of(context).activeMeds.isEmpty)
              const Text('Primero agrega un medicamento en «Mis medicamentos».',
                  style: TextStyle(color: AppColors.muted))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in AppScope.of(context).activeMeds)
                    ChoiceChipTile(
                      label: '${m.name} · ${fmtTime(m.time)}',
                      selected: _medId == m.id,
                      onTap: () => setState(() {
                        _medId = m.id;
                        _medError = null;
                        _time = m.time; // la hora del medicamento
                        if (!_titleEdited) _title.text = 'Tomar ${m.name}';
                      }),
                    ),
                ],
              ),
            if (_medError != null) ...[
              const SizedBox(height: 10),
              ErrorBanner(_medError!),
            ],
          ],
          const FieldLabel('Título'),
          IconTextField(
            controller: _title,
            icon: Icons.notifications_none,
            onChanged: (_) => _titleEdited = true,
          ),
          // Letra grande: la fecha arriba y la hora abajo.
          Builder(builder: (context) {
            final fecha = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FieldLabel('Fecha'),
                PickerField(
                  icon: Icons.event_outlined,
                  text: shortDate(_date),
                  onTap: _pickDate,
                ),
              ],
            );
            final hora = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FieldLabel('Hora'),
                PickerField(
                  icon: Icons.schedule,
                  text: fmtTime(_time),
                  onTap: _pickTime,
                ),
              ],
            );
            if (usarLista(context)) {
              return Column(children: [fecha, hora]);
            }
            return Row(children: [
              Expanded(child: fecha),
              const SizedBox(width: 12),
              Expanded(child: hora),
            ]);
          }),
          const FieldLabel('Repetir'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChipTile(
                label: 'Solo una vez',
                selected: !_daily,
                onTap: () => setState(() => _daily = false),
              ),
              ChoiceChipTile(
                label: 'Todos los días',
                selected: _daily,
                onTap: () => setState(() => _daily = true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
'@

Escribir 'lib\views\medicamentos_view.dart' @'
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

enum _MedFilter {
  activos('Activos'),
  inactivos('Inactivos'),
  todos('Todos');

  const _MedFilter(this.label);
  final String label;
}

/// Pide confirmar una toma mostrando el medicamento, la hora programada y la
/// fecha y hora actuales (que son las que se guardan).
Future<bool> _confirmIntake(
    BuildContext context, Medication med, bool taken) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(taken ? '¿Ya tomaste este medicamento?' : '¿No lo tomaste?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(med.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text(med.detail, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          Text('Hora programada: ${fmtTime(med.time)}'),
          Text('Se guardará: ${fmtDateTime(DateTime.now())}'),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
            onPressed: () => Navigator.pop(context, true),
            child: Text(taken ? 'Sí, la tomé' : 'Sí, no la tomé')),
      ],
    ),
  );
  return ok == true;
}

/// 06 · Mis medicamentos
class MisMedicamentosScreen extends StatefulWidget {
  const MisMedicamentosScreen({super.key});

  @override
  State<MisMedicamentosScreen> createState() => _MisMedicamentosScreenState();
}

class _MisMedicamentosScreenState extends State<MisMedicamentosScreen> {
  _MedFilter _filter = _MedFilter.activos;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final total = s.todayMeds.length;
    final next = s.nextMed;
    final shown = s.meds.where((m) {
      switch (_filter) {
        case _MedFilter.activos:
          return m.active;
        case _MedFilter.inactivos:
          return !m.active;
        case _MedFilter.todos:
          return true;
      }
    }).toList();

    return AppScaffold(
      title: 'Mis medicamentos',
      showNav: true,
      tab: NavTab.inicio,
      bottomAction: s.can(Permission.agregarMedicamento)
          ? PrimaryButton(
              label: 'Agregar medicamento',
              icon: Icons.add,
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.agregarMedicamento),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SoftCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text('Progreso de hoy',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Text('${s.takenCount} de $total',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.forest)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: total == 0 ? 0 : s.takenCount / total,
                    backgroundColor: AppColors.sageLine,
                    color: AppColors.forest,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pushNamed(context, Routes.tomas),
              icon: const Icon(Icons.history, size: 20),
              label: const Text('Ver historial de tomas'),
            ),
          ),
          const FieldLabel('Medicamentos programados'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _MedFilter.values)
                ChoiceChipTile(
                  label: f.label,
                  selected: f == _filter,
                  onTap: () => setState(() => _filter = f),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final m in shown) ...[
            _MedTile(med: m, isNext: identical(m, next)),
            const SizedBox(height: 12),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                    s.meds.isEmpty
                        ? 'Aún no hay medicamentos registrados.'
                        : 'No hay medicamentos en este filtro.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MedTile extends StatelessWidget {
  const _MedTile({required this.med, required this.isNext});
  final Medication med;
  final bool isNext;

  Future<void> _take(BuildContext context, AppState s) async {
    if (!await _confirmIntake(context, med, true)) return;
    s.takeMed(med);
    if (!context.mounted) return;
    Navigator.pushNamed(context, Routes.medicamentoRegistrado, arguments: med);
  }

  Future<void> _skip(BuildContext context, AppState s) async {
    if (!await _confirmIntake(context, med, false)) return;
    s.skipMed(med);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text('${med.name}: registrado como no tomado')));
  }

  Future<void> _toggleActive(BuildContext context, AppState s) async {
    if (med.active) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('¿Desactivar ${med.name}?'),
          content: const Text(
              'Ya no aparecerá en tus tomas de hoy, pero su historial se '
              'conserva. Puedes volver a activarlo cuando quieras.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Desactivar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    s.setMedActive(med, !med.active);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canManage = s.can(Permission.agregarMedicamento);
    return Opacity(
      opacity: med.active ? 1 : 0.6,
      child: SoftCard(
        color: isNext ? const Color(0xFFFFFBEA) : Colors.white,
        borderColor: isNext ? const Color(0xFFE9D48A) : AppColors.sageLine,
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  !med.active
                      ? Icons.pause_circle_outline
                      : med.taken
                          ? Icons.check_circle
                          : med.skipped
                              ? Icons.cancel_outlined
                              : isNext
                                  ? Icons.access_time_filled
                                  : Icons.radio_button_unchecked,
                  color: !med.active
                      ? AppColors.muted
                      : med.taken
                          ? AppColors.forest
                          : med.skipped
                              ? AppColors.danger
                              : isNext
                                  ? AppColors.amber
                                  : AppColors.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(med.name,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          if (isNext) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.amberSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text('Próxima',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.amber)),
                            ),
                          ],
                        ],
                      ),
                      Text(med.detail,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.muted)),
                      if (med.days.length < 7)
                        Text(weekdaysLabel(med.days),
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.amber)),
                      Row(
                        children: [
                          const Icon(Icons.schedule,
                              size: 14, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(fmtTime(med.time),
                                style: const TextStyle(
                                    fontSize: 13, color: AppColors.muted)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Estado o botones de la toma, a lo ancho debajo del nombre:
            // así nunca se aprietan, aunque la letra sea grande.
            const SizedBox(height: 10),
            if (!med.active)
              const Text('Inactivo',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted))
            else if (!med.takesToday)
              const Text('Hoy no toca',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted))
            else if (med.taken)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.sageLine),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 16, color: AppColors.forest),
                    SizedBox(width: 4),
                    Text('Tomado',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.forest)),
                  ],
                ),
              )
            else if (med.skipped)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.close, size: 16, color: AppColors.danger),
                  SizedBox(width: 4),
                  Text('No tomado',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.danger)),
                ],
              )
            else if (!s.can(Permission.marcarToma))
              const Text('Pendiente',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted))
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.sage,
                        foregroundColor: AppColors.forestDark,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () => _take(context, s),
                      child: const Text('Tomar',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () => _skip(context, s),
                      child: const Text('No la tomé'),
                    ),
                  ),
                ],
              ),
            if (canManage) ...[
              const Divider(height: 16, color: AppColors.sageLine),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => Navigator.pushNamed(
                          context, Routes.editarMedicamento,
                          arguments: med),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const FittedBox(
                          fit: BoxFit.scaleDown, child: Text('Editar')),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _toggleActive(context, s),
                      icon: Icon(
                          med.active
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline,
                          size: 18),
                      label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(med.active ? 'Desactivar' : 'Activar')),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Historial de tomas: se puede filtrar por fecha y por medicamento.
class TomasScreen extends StatefulWidget {
  const TomasScreen({super.key});

  @override
  State<TomasScreen> createState() => _TomasScreenState();
}

class _TomasScreenState extends State<TomasScreen> {
  DateTime? _day;
  String? _med; // nombre del medicamento (null = todos)

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await pickSimpleDate(
      context,
      initial: _day ?? now,
      first: DateTime(2000),
      last: now,
    );
    if (d != null) setState(() => _day = d);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final names = {for (final i in s.intakes) i.medicationName}.toList()..sort();
    final list = s.intakes
        .where((i) =>
            (_day == null || isSameDay(i.at, _day!)) &&
            (_med == null || i.medicationName == _med))
        .toList();

    return AppScaffold(
      title: 'Historial de tomas',
      showNav: true,
      tab: NavTab.inicio,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: PickerField(
                  icon: Icons.event_outlined,
                  text: _day == null
                      ? 'Todas las fechas'
                      : '${relativeDay(_day!)}, ${shortDate(_day!)}',
                  onTap: _pickDay,
                ),
              ),
              if (_day != null)
                IconButton(
                  tooltip: 'Quitar filtro de fecha',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _day = null),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChipTile(
                label: 'Todos los medicamentos',
                selected: _med == null,
                onTap: () => setState(() => _med = null),
              ),
              for (final n in names)
                ChoiceChipTile(
                  label: n,
                  selected: _med == n,
                  onTap: () => setState(() => _med = n),
                ),
            ],
          ),
          const SizedBox(height: 14),
          for (final i in list) ...[
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                      i.taken
                          ? Icons.check_circle_outline
                          : Icons.cancel_outlined,
                      color: i.taken ? AppColors.forest : AppColors.danger),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.medicationName,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(i.taken ? 'Tomado' : 'No tomado',
                            style: TextStyle(
                                fontSize: 12,
                                color: i.taken
                                    ? AppColors.muted
                                    : AppColors.danger)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(relativeDay(i.at),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      Text(fmtTime(TimeOfDay.fromDateTime(i.at)),
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No hay tomas registradas con estos filtros.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Editar un medicamento ya registrado (nombre, dosis, frecuencia y hora).
class EditarMedicamentoScreen extends StatefulWidget {
  const EditarMedicamentoScreen({super.key, required this.med});
  final Medication med;

  @override
  State<EditarMedicamentoScreen> createState() =>
      _EditarMedicamentoScreenState();
}

class _EditarMedicamentoScreenState extends State<EditarMedicamentoScreen> {
  static const _whenOptions = [
    'con el desayuno',
    'con la comida',
    'con la cena',
    '',
  ];
  static const _whenLabels = ['Desayuno', 'Comida', 'Cena', 'Otro horario'];

  late final TextEditingController _name =
      TextEditingController(text: widget.med.name);
  late final TextEditingController _dose =
      TextEditingController(text: widget.med.dose);
  late int _when = _whenOptions.indexOf(widget.med.when).clamp(0, 3).toInt();
  late TimeOfDay _time = widget.med.time;
  late Set<int> _days = {...widget.med.days};
  String? _nameError;
  String? _daysError;

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await pickSimpleTime(context, _time);
    if (t != null) setState(() => _time = t);
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'Escribe el nombre del medicamento');
      return;
    }
    if (_days.isEmpty) {
      setState(() => _daysError = 'Marca al menos un día');
      return;
    }
    AppScope.of(context).updateMed(widget.med,
        days: _days,
        name: _name.text,
        dose: _dose.text,
        when: _whenOptions[_when],
        time: _time);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Editar medicamento',
      bottomAction: PrimaryButton(
        label: 'Guardar cambios',
        icon: Icons.check,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Nombre del medicamento'),
          IconTextField(
            controller: _name,
            icon: Icons.medication_outlined,
            errorText: _nameError,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const FieldLabel('Dosis'),
          IconTextField(
            controller: _dose,
            icon: Icons.wb_sunny_outlined,
            textCapitalization: TextCapitalization.none,
          ),
          const FieldLabel('Frecuencia (¿cuándo se toma?)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _whenLabels.length; i++)
                ChoiceChipTile(
                  label: _whenLabels[i],
                  selected: i == _when,
                  onTap: () => setState(() => _when = i),
                ),
            ],
          ),
          const FieldLabel('¿Qué días lo tomas?'),
          DaysPicker(
            selected: _days,
            onChanged: (d) => setState(() {
              _days = d;
              _daysError = null;
            }),
          ),
          if (_daysError != null) ...[
            const SizedBox(height: 10),
            ErrorBanner(_daysError!),
          ],
          const FieldLabel('Hora programada'),
          SoftCard(
            color: AppColors.sageSoft,
            onTap: _pickTime,
            child: Row(
              children: [
                const Icon(Icons.schedule, color: AppColors.forest),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(fmtTime(_time),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                const Text('Cambiar',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forest)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 07 · Agregar medicamento
class AgregarMedicamentoScreen extends StatefulWidget {
  const AgregarMedicamentoScreen({super.key});

  @override
  State<AgregarMedicamentoScreen> createState() =>
      _AgregarMedicamentoScreenState();
}

class _AgregarMedicamentoScreenState extends State<AgregarMedicamentoScreen> {
  // Momentos del día y su hora sugerida. Se pueden marcar varios a la vez.
  static const _slots = [
    ('Desayuno', 'con el desayuno', TimeOfDay(hour: 8, minute: 0)),
    ('Comida', 'con la comida', TimeOfDay(hour: 14, minute: 0)),
    ('Cena', 'con la cena', TimeOfDay(hour: 20, minute: 0)),
    ('Otro horario', '', TimeOfDay(hour: 12, minute: 0)),
  ];

  final _name = TextEditingController();
  final _dose = TextEditingController();
  final Set<int> _selected = {0};
  final Map<int, TimeOfDay> _times = {
    for (var i = 0; i < _slots.length; i++) i: _slots[i].$3,
  };
  String? _nameError;
  String? _slotError;
  bool _remind = true; // crear recordatorio diario por cada horario
  Set<int> _days = {1, 2, 3, 4, 5, 6, 7};
  String? _daysError;

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  void _toggle(int i) {
    setState(() {
      if (!_selected.remove(i)) _selected.add(i);
      _slotError = null;
    });
  }

  Future<void> _pickTime(int i) async {
    final t = await pickSimpleTime(context, _times[i]!);
    if (t != null) setState(() => _times[i] = t);
  }

  void _save() {
    var ok = true;
    if (_name.text.trim().isEmpty) {
      _nameError = 'Escribe el nombre del medicamento';
      ok = false;
    }
    if (_selected.isEmpty) {
      _slotError = 'Marca al menos un horario';
      ok = false;
    }
    if (_days.isEmpty) {
      _daysError = 'Marca al menos un día';
      ok = false;
    }
    if (!ok) {
      setState(() {});
      return;
    }
    final state = AppScope.of(context);
    final base = DateTime.now().microsecondsSinceEpoch;
    // Un mismo medicamento en varios horarios = una entrada por horario.
    for (final i in _selected.toList()..sort()) {
      final med = Medication(
        id: '$base-$i',
        name: _name.text.trim(),
        dose: _dose.text.trim(),
        when: _slots[i].$2,
        time: _times[i]!,
        days: {..._days},
      );
      state.addMed(med);
      // Recordatorio diario vinculado a este medicamento.
      if (_remind && state.can(Permission.administrarRecordatorios)) {
        state.addReminder(Reminder(
          id: '$base-r$i',
          kind: ReminderKind.medicamento,
          title: 'Tomar ${med.name}',
          time: med.time,
          date: DateTime.now(),
          daily: true,
          medicationId: med.id,
          weekdays: _days.length == 7 ? null : {..._days},
        ));
      }
    }
    Navigator.pop(context); // vuelve a Mis medicamentos
  }

  @override
  Widget build(BuildContext context) {
    final order = _selected.toList()..sort();
    return AppScaffold(
      title: 'Agregar medicamento',
      bottomAction: PrimaryButton(
        label: 'Guardar medicamento',
        icon: Icons.check,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Nombre del medicamento'),
          IconTextField(
            controller: _name,
            icon: Icons.medication_outlined,
            hint: 'Ej. Metformina',
            errorText: _nameError,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const FieldLabel('Dosis'),
          IconTextField(
            controller: _dose,
            icon: Icons.wb_sunny_outlined,
            hint: 'Ej. 850 mg',
            textCapitalization: TextCapitalization.none,
          ),
          const FieldLabel('Frecuencia: ¿cuándo se toma? (marca varios)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _slots.length; i++)
                ChoiceChipTile(
                  label: _slots[i].$1,
                  selected: _selected.contains(i),
                  onTap: () => _toggle(i),
                ),
            ],
          ),
          if (_slotError != null) ...[
            const SizedBox(height: 10),
            ErrorBanner(_slotError!),
          ],
          const FieldLabel('¿Qué días lo tomas?'),
          DaysPicker(
            selected: _days,
            onChanged: (d) => setState(() {
              _days = d;
              _daysError = null;
            }),
          ),
          if (_daysError != null) ...[
            const SizedBox(height: 10),
            ErrorBanner(_daysError!),
          ],
          if (order.isNotEmpty) const FieldLabel('Hora de cada toma'),
          for (final i in order) ...[
            SoftCard(
              color: AppColors.sageSoft,
              onTap: () => _pickTime(i),
              child: Row(
                children: [
                  const Icon(Icons.schedule, color: AppColors.forest),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_slots[i].$1,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  Text(fmtTime(_times[i]!),
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.forestDark)),
                  const SizedBox(width: 8),
                  const Text('Cambiar',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forest)),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (AppScope.of(context).can(Permission.administrarRecordatorios))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Recordarme a cada hora',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'Crea un recordatorio diario ligado a este medicamento'),
              value: _remind,
              onChanged: (v) => setState(() => _remind = v),
            ),
        ],
      ),
    );
  }
}

/// Selector de hora con tres ruedas (hora · minutos · a. m./p. m.).
class TimeWheel extends StatefulWidget {
  const TimeWheel({super.key, required this.initial, required this.onChanged});
  final TimeOfDay initial;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<TimeWheel> {
  late int _hour12; // 1..12
  late int _minute;
  late bool _pm;
  late final FixedExtentScrollController _hc;
  late final FixedExtentScrollController _mc;
  late final FixedExtentScrollController _pc;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    _hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    _minute = t.minute;
    _pm = t.period == DayPeriod.pm;
    _hc = FixedExtentScrollController(initialItem: _hour12 - 1);
    _mc = FixedExtentScrollController(initialItem: _minute);
    _pc = FixedExtentScrollController(initialItem: _pm ? 1 : 0);
  }

  @override
  void dispose() {
    _hc.dispose();
    _mc.dispose();
    _pc.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(
      TimeOfDay(hour: (_hour12 % 12) + (_pm ? 12 : 0), minute: _minute));

  Widget _wheel(FixedExtentScrollController c, List<String> items,
      ValueChanged<int> onSel, double width) {
    return SizedBox(
      width: scaled(context, width),
      child: CupertinoPicker(
        scrollController: c,
        itemExtent: scaled(context, 40),
        onSelectedItemChanged: (i) {
          onSel(i);
          _emit();
        },
        children: [
          for (final t in items)
            Center(
              child: Text(t,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: scaled(context, 130),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _wheel(_hc, [for (var h = 1; h <= 12; h++) '$h'],
              (i) => _hour12 = i + 1, 64),
          const Text(':',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          _wheel(_mc, [for (var m = 0; m < 60; m++) m.toString().padLeft(2, '0')],
              (i) => _minute = i, 64),
          _wheel(_pc, const ['a. m.', 'p. m.'], (i) => _pm = i == 1, 84),
        ],
      ),
    );
  }
}

/// 08 · Medicamento registrado
class MedicamentoRegistradoScreen extends StatelessWidget {
  const MedicamentoRegistradoScreen({super.key, required this.med});
  final Medication med;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.sageSoft, AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: ScrollableFill(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                // Foto de medicinas del diseño: guardar en assets/medicinas.png.
                const AppImage('assets/medicinas.png', height: 130),
                const SizedBox(height: 8),
                Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(
                      color: AppColors.forest, shape: BoxShape.circle),
                  child:
                      const Icon(Icons.check, size: 52, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Text('Medicamento', style: scriptStyle(36)),
                Text('Registrado', style: scriptStyle(46)),
                const SizedBox(height: 24),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(Icons.medication_outlined,
                                color: AppColors.forest),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(med.name,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700)),
                                  Text(med.detail,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.muted)),
                                  Text(fmtTime(med.time),
                                      style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        decoration: const BoxDecoration(
                          color: AppColors.sageSoft,
                          borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(18)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.check_circle,
                                size: 18, color: AppColors.forest),
                            SizedBox(width: 8),
                            Flexible(child: Text('Tomado correctamente',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.forest))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                PrimaryButton(
                  label: 'Aceptar',
                  onPressed: () => Navigator.pop(context), // Mis medicamentos
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
'@

Escribir 'lib\views\glucosa_view.dart' @'
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

// Límites fisiológicos: los glucómetros marcan "LO" por debajo de 20 y
// "HI" por encima de 600 mg/dL, así que no se aceptan valores fuera de eso.
const _gMin = 20;
const _gMax = 600;

Color _gaugeColor(int v, int low, int high) {
  if (v < low) return AppColors.amber;
  if (v > high) return AppColors.danger;
  return AppColors.forest;
}

const _disclaimer =
    'Aviso informativo: no es un diagnóstico ni sustituye la atención de un '
    'profesional de salud.';

/// Aviso (no alarma) cuando un valor queda fuera del rango objetivo.
class _RangeNotice extends StatelessWidget {
  const _RangeNotice({required this.value, required this.low, required this.high});
  final int value;
  final int low;
  final int high;

  @override
  Widget build(BuildContext context) {
    final msg = value < low
        ? 'Este valor está por debajo de tu rango objetivo ($low–$high $glucoseUnit).'
        : 'Este valor está por encima de tu rango objetivo ($low–$high $glucoseUnit).';
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.amberSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: AppColors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(msg,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(_disclaimer,
                style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// 03 · Registrar glucosa (o corregir un registro si se pasa [editing]).
class RegistrarGlucosaScreen extends StatefulWidget {
  const RegistrarGlucosaScreen({super.key, this.editing});
  final GlucoseReading? editing;

  @override
  State<RegistrarGlucosaScreen> createState() => _RegistrarGlucosaScreenState();
}

class _RegistrarGlucosaScreenState extends State<RegistrarGlucosaScreen> {
  late int _value = widget.editing?.value ?? 112;
  late GlucoseMoment _moment = widget.editing?.moment ?? GlucoseMoment.ayunas;
  late DateTime _at = widget.editing?.at ?? DateTime.now();
  late final TextEditingController _notes =
      TextEditingController(text: widget.editing?.notes ?? '');

  Timer? _hold;

  Future<void> _pickDate() async {
    final d = await pickSimpleDate(
      context,
      initial: _at,
      first: DateTime(2000),
      last: DateTime.now(),
    );
    if (d != null) {
      setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
    }
  }

  Future<void> _pickTime() async {
    final t = await pickSimpleTime(context, TimeOfDay.fromDateTime(_at));
    if (t != null) {
      setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
    }
  }

  void _step(int d) {
    final next = (_value + d).clamp(_gMin, _gMax).toInt();
    if (next == _value) {
      _hold?.cancel();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(d > 0
                ? 'El valor máximo permitido es $_gMax mg/dL'
                : 'El valor mínimo permitido es $_gMin mg/dL')));
      return;
    }
    setState(() => _value = next);
  }

  // Mantener presionado repite el cambio, cada vez más rápido.
  void _startHold(int d) {
    var ticks = 0;
    _hold?.cancel();
    _hold = Timer.periodic(const Duration(milliseconds: 120), (_) {
      ticks++;
      _step(d * (ticks > 15 ? 10 : (ticks > 6 ? 5 : 1)));
    });
  }

  void _stopHold() => _hold?.cancel();

  @override
  void dispose() {
    _hold?.cancel();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_at.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      messenger.showSnackBar(const SnackBar(
          content: Text('La fecha y hora no pueden ser futuras')));
      return;
    }
    final state = AppScope.of(context);
    final editing = widget.editing;
    if (editing != null) {
      // Corregir un dato siempre pide confirmación.
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('¿Guardar la corrección?'),
          content: Text(
              'El registro pasará de ${editing.value} a $_value $glucoseUnit '
              '(${fmtDateTime(_at)}).'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Sí, corregir')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      state.updateReading(editing,
          value: _value, moment: _moment, at: _at, notes: _notes.text);
      Navigator.pop(context);
      messenger.showSnackBar(
          const SnackBar(content: Text('Registro corregido')));
      return;
    }
    final r = state.addReading(_value, _moment, at: _at, notes: _notes.text);
    // Reemplaza el formulario: «Aceptar» en 04 regresa al menú.
    Navigator.pushReplacementNamed(context, Routes.glucosaRegistrada,
        arguments: r);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final low = s.targetMin;
    final high = s.targetMax;
    final color = _gaugeColor(_value, low, high);
    final t = (_value - _gMin) / (_gMax - _gMin);

    return AppScaffold(
      title: widget.editing == null ? 'Registrar glucosa' : 'Corregir glucosa',
      showNav: true,
      tab: NavTab.inicio,
      bottomAction: PrimaryButton(
        label: widget.editing == null ? 'Guardar registro' : 'Guardar corrección',
        icon: Icons.check,
        onPressed: _save,
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          SizedBox(
            width: 250,
            height: 230,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GaugePainter(t: t, color: color),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Tu nivel actual',
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    Semantics(
                      liveRegion: true,
                      child: Text('$_value',
                          style: const TextStyle(
                              fontSize: 56,
                              height: 1.05,
                              fontWeight: FontWeight.w800,
                              color: AppColors.forestDark)),
                    ),
                    const Text(glucoseUnit,
                        style: TextStyle(fontSize: 15, color: AppColors.muted)),
                  ],
                ),
                ),
                Positioned(
                  left: 4,
                  bottom: 0,
                  child: _RoundStep(
                      icon: Icons.remove,
                      label: 'Bajar',
                      onTap: () => _step(-1),
                      onHoldStart: () => _startHold(-1),
                      onHoldEnd: _stopHold),
                ),
                Positioned(
                  right: 4,
                  bottom: 0,
                  child: _RoundStep(
                      icon: Icons.add,
                      label: 'Subir',
                      onTap: () => _step(1),
                      onHoldStart: () => _startHold(1),
                      onHoldEnd: _stopHold),
                ),
              ],
            ),
          ),
          const Text('Toca – o + (o mantenlo presionado) para ajustar',
              style: TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 12),
          const Align(
              alignment: Alignment.centerLeft,
              child: FieldLabel('Momento de la medición')),
          Row(
            children: [
              for (final m in GlucoseMoment.values)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                        right: m == GlucoseMoment.antesDeDormir ? 0 : 10),
                    child: _MomentTile(
                      moment: m,
                      selected: m == _moment,
                      onTap: () => setState(() => _moment = m),
                    ),
                  ),
                ),
            ],
          ),
          const Align(
              alignment: Alignment.centerLeft,
              child: FieldLabel('Fecha y hora')),
          // Letra grande: la fecha arriba y la hora abajo.
          Builder(builder: (context) {
            final fecha = PickerField(
              icon: Icons.event_outlined,
              text: '${relativeDay(_at)}, ${shortDate(_at)}',
              onTap: _pickDate,
            );
            final hora = PickerField(
              icon: Icons.schedule,
              text: fmtTime(TimeOfDay.fromDateTime(_at)),
              onTap: _pickTime,
            );
            if (usarLista(context)) {
              return Column(
                  children: [fecha, const SizedBox(height: 10), hora]);
            }
            return Row(children: [
              Expanded(child: fecha),
              const SizedBox(width: 10),
              Expanded(child: hora),
            ]);
          }),
          const Align(
              alignment: Alignment.centerLeft,
              child: FieldLabel('Observaciones (opcional)')),
          IconTextField(
            controller: _notes,
            icon: Icons.notes,
            hint: 'Ej. Me sentía mareado',
          ),
          const SizedBox(height: 14),
          Text('Tu rango objetivo: $low–$high $glucoseUnit',
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          if (_value < low || _value > high) ...[
            const SizedBox(height: 10),
            _RangeNotice(value: _value, low: low, high: high),
          ],
        ],
      ),
    );
  }
}

class _RoundStep extends StatelessWidget {
  const _RoundStep(
      {required this.icon,
      required this.label,
      required this.onTap,
      required this.onHoldStart,
      required this.onHoldEnd});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.forest,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          onLongPress: onHoldStart,
          onTapUp: (_) => onHoldEnd(),
          onTapCancel: onHoldEnd,
          child: SizedBox(
              width: 52, height: 52, child: Icon(icon, color: Colors.white)),
        ),
      ),
    );
  }
}

class _MomentTile extends StatelessWidget {
  const _MomentTile(
      {required this.moment, required this.selected, required this.onTap});
  final GlucoseMoment moment;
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
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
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
              Icon(moment.icon,
                  size: 26,
                  color: selected ? AppColors.forest : AppColors.muted),
              const SizedBox(height: 6),
              Text(moment.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.t, required this.color});
  final double t; // 0..1
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - stroke;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = 0.75 * math.pi; // 135°
    const sweep = 1.5 * math.pi; // 270°

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.sageLine;
    canvas.drawArc(rect, start, sweep, false, track);

    final prog = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, start, sweep * t.clamp(0.0, 1.0), false, prog);

    final a = start + sweep * t.clamp(0.0, 1.0);
    final thumb = Offset(
        center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
    canvas.drawCircle(thumb, 11, Paint()..color = Colors.white);
    canvas.drawCircle(
        thumb,
        11,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.t != t || old.color != color;
}

/// 04 · Glucosa registrada
class GlucosaRegistradaScreen extends StatelessWidget {
  const GlucosaRegistradaScreen({super.key, required this.reading});
  final GlucoseReading reading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.sageSoft, AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: ScrollableFill(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                      color: AppColors.sageSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.water_drop,
                      size: 40, color: AppColors.forest),
                ),
                const SizedBox(height: 16),
                Text('Glucosa', style: scriptStyle(36)),
                Text('Registrada', style: scriptStyle(46)),
                const SizedBox(height: 24),
                SoftCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Row('Valor', '${reading.value} ${reading.unit}'),
                      const Divider(height: 1, color: AppColors.sageLine),
                      _Row('Rango objetivo',
                          '${reading.targetMin}–${reading.targetMax} ${reading.unit}'),
                      const Divider(height: 1, color: AppColors.sageLine),
                      _Row('Momento', reading.moment.label),
                      const Divider(height: 1, color: AppColors.sageLine),
                      _Row('Fecha y hora', fmtDateTime(reading.at)),
                      if (reading.notes.isNotEmpty) ...[
                        const Divider(height: 1, color: AppColors.sageLine),
                        _Row('Observaciones', reading.notes),
                      ],
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        decoration: const BoxDecoration(
                          color: AppColors.sageSoft,
                          borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(18)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.check,
                                size: 18, color: AppColors.forest),
                            SizedBox(width: 8),
                            Flexible(child: Text('Guardado correctamente',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.forest))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (reading.outOfRange) ...[
                  const SizedBox(height: 14),
                  _RangeNotice(
                      value: reading.value,
                      low: reading.targetMin,
                      high: reading.targetMax),
                ],
                const Spacer(flex: 2),
                PrimaryButton(
                  label: 'Aceptar',
                  onPressed: () => Navigator.popUntil(
                      context, (r) => r.settings.name == Routes.menu),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: AppColors.muted)),
            Flexible(
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}
'@

Escribir 'lib\views\menu_view.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../routes.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// 02 · Menú principal
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final last = s.lastReading;

    final user = s.user!;
    final isOwner = user.role.isCliente;

    return AppScaffold(
      showBack: false,
      showNav: true,
      tab: NavTab.inicio,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Brillo de la esquina (amarillo y verde), como en el diseño.
          Positioned(
            top: -60,
            left: -60,
            child: IgnorePointer(
              child: Stack(
                children: [
                  Container(
                    width: 170,
                    height: 170,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, color: Color(0xFFF6E58B)),
                  ),
                  Container(
                    width: 125,
                    height: 125,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, color: Color(0xFFB9D17C)),
                  ),
                ],
              ),
            ),
          ),
          _content(context, s, last, user, isOwner),
        ],
      ),
    );
  }

  String _mensaje(UserRole role, String? cliente) {
    final nombre = (cliente ?? 'tu familiar').split(' ').first;
    switch (role) {
      case UserRole.cliente:
        return 'Hoy es un gran día para cuidar de tu salud.';
      case UserRole.operador:
        return 'Gracias por acompañar a $nombre en su cuidado de hoy.';
      case UserRole.administrador:
        return 'Revisa el avance de $nombre y mantén todo al día.';
    }
  }

  Widget _content(BuildContext context, AppState s, GlucoseReading? last,
      AppUser user, bool isOwner) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('¡Hola, ${s.displayName}!',
                        style: scriptStyle(34, color: AppColors.forestDark)),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 250,
                      child: Text(
                        _mensaje(user.role, s.patient?.nombre),
                        style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D211A)),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.wb_sunny_rounded,
                  size: 44, color: Color(0xFFF2BE45)),
            ],
          ),
          if (!isOwner) ...[
            const SizedBox(height: 12),
            RoleBanner(role: user.role, patientName: s.patient?.nombre),
          ],
          const SizedBox(height: 20),
          // Resumen propio de cada rol (cliente, operador, administrador).
          const RoleDashboard(),
          const DashboardExtras(),
          _MenuPill(
            icon: Icons.water_drop_outlined,
            iconColor: _blue,
            tall: true,
            // Sin permiso para registrar, la tarjeta lleva al historial.
            onTap: () => Navigator.pushNamed(
              context,
              s.can(Permission.registrarGlucosa)
                  ? Routes.glucosa
                  : Routes.historial,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Última glucosa',
                    style: TextStyle(fontSize: 13, color: AppColors.muted)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    last == null ? '—' : '${last.value} mg/dL',
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.forestDark),
                  ),
                ),
                if (last != null) ...[
                  Text('${last.moment.label} · ${ago(last.at)}',
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(fontSize: 13, color: AppColors.muted)),
                  // Indicador informativo (no es un diagnóstico).
                  Text(
                      last.isLow
                          ? 'Por debajo de tu rango (informativo)'
                          : last.isHigh
                              ? 'Por encima de tu rango (informativo)'
                              : 'Dentro de tu rango',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: last.outOfRange
                              ? AppColors.amber
                              : AppColors.forest)),
                ],
              ],
            ),
          ),
          if (s.can(Permission.registrarGlucosa)) ...[
            const SizedBox(height: 16),
            _MenuPill(
              icon: Icons.water_drop_outlined,
              iconColor: _blue,
              label: 'Registrar glucosa',
              onTap: () => Navigator.pushNamed(context, Routes.glucosa),
            ),
          ],
          if (s.can(Permission.verMedicamentos)) ...[
            const SizedBox(height: 16),
            _MenuPill(
              icon: Icons.medication_outlined,
              iconWidget: const _CapsuleIcon(),
              label: isOwner ? 'Mis medicamentos' : 'Medicamentos',
              onTap: () => Navigator.pushNamed(context, Routes.medicamentos),
            ),
          ],
          if (s.can(Permission.verAlimentacion)) ...[
            const SizedBox(height: 16),
            _MenuPill(
              icon: Icons.restaurant,
              iconColor: const Color(0xFF333333),
              label: isOwner ? 'Mi alimentación' : 'Alimentación',
              onTap: () => Navigator.pushNamed(context, Routes.alimentacion),
            ),
          ],
          if (s.can(Permission.verRecordatorios)) ...[
            const SizedBox(height: 16),
            _MenuPill(
              icon: Icons.schedule,
              iconColor: const Color(0xFF666666),
              label: 'Recordatorios',
              onTap: () => Navigator.pushNamed(context, Routes.recordatorios),
            ),
          ],
          if (s.can(Permission.verMotivacion)) ...[
            const SizedBox(height: 16),
            _MenuPill(
              icon: Icons.favorite_border,
              iconColor: AppColors.danger,
              label: 'Motivación',
              onTap: () => Navigator.pushNamed(context, Routes.motivacion),
            ),
          ],
          const DisclaimerNote(),
        ],
    );
  }
}

const _blue = Color(0xFF3E7FB5);

class _CapsuleIcon extends StatelessWidget {
  const _CapsuleIcon();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _CapsulePainter());
}

class _CapsulePainter extends CustomPainter {
  const _CapsulePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF777777)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.785);
    final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 22, height: 11),
        const Radius.circular(5.5));
    canvas.drawRRect(r, paint);
    canvas.drawLine(const Offset(0, -5.5), const Offset(0, 5.5), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CapsulePainter old) => false;
}

class _MenuPill extends StatelessWidget {
  const _MenuPill({
    required this.icon,
    required this.onTap,
    this.label,
    this.child,
    this.iconWidget,
    this.tall = false,
    this.iconColor = AppColors.forest,
  });
  final IconData icon;
  final String? label;
  final Widget? child;
  final Widget? iconWidget;
  final bool tall;
  final Color iconColor;
  final VoidCallback onTap;

  Widget _fallbackIcon() => Container(
        decoration:
            const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: iconWidget ?? Icon(icon, size: 24, color: iconColor),
      );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(tall ? 32 : 28),
        child: InkWell(
          borderRadius: BorderRadius.circular(tall ? 32 : 28),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: tall ? 92 : 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              children: [
                // Círculo blanco con el ícono.
                SizedBox(
                  width: scaled(context, 46),
                  height: scaled(context, 46),
                  child: _fallbackIcon(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Center(
                    // La etiqueta cabe completa en un renglón (se ajusta
                    // sola): nunca se parte una palabra a la mitad.
                    child: child ??
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label!,
                              maxLines: 1,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.forestDark)),
                        ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
'@

Escribir 'lib\widgets\buttons.dart' @'
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          backgroundColor: AppColors.sage,
          foregroundColor: AppColors.forestDark,
          disabledBackgroundColor: AppColors.sageLine,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: GoogleFonts.lora(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: scaled(context, 20)),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}
'@

Escribir 'lib\widgets\nav_scaffold.dart' @'
import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme.dart';

/// Pestañas de la barra inferior. El orden coincide con el diagrama.
enum NavTab {
  inicio('Inicio', Icons.home_outlined, Routes.menu),
  historial('Historial', Icons.bar_chart_rounded, Routes.historial),
  alimentacion('Alimentación', Icons.restaurant, Routes.alimentacion),
  ajustes('Ajustes', Icons.settings_outlined, Routes.ajustes);

  const NavTab(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

/// Estructura común: encabezado con «atrás» y título, contenido, acción
/// inferior opcional y barra de navegación opcional.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.child,
    this.title,
    this.showBack = true,
    this.tab,
    this.showNav = false,
    this.bottomAction,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 16),
    this.scrollable = true,
  });

  final String? title;
  final Widget child;
  final bool showBack;

  /// Pestaña resaltada en la barra inferior (solo si [showNav]).
  final NavTab? tab;
  final bool showNav;
  final Widget? bottomAction;
  final EdgeInsets padding;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: scaled(context, 48),
                      child: showBack
                          ? IconButton(
                              tooltip: 'Regresar',
                              onPressed: () => Navigator.maybePop(context),
                              icon: const Icon(Icons.chevron_left_rounded,
                                  size: 32, color: AppColors.forestDark),
                            )
                          : null,
                    ),
                    // El título siempre en un renglón: se ajusta al ancho.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title!,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    SizedBox(width: scaled(context, 48)),
                  ],
                ),
              ),
            Expanded(
              child: scrollable
                  ? SingleChildScrollView(padding: padding, child: child)
                  : Padding(padding: padding, child: child),
            ),
            if (bottomAction != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: bottomAction,
              ),
            if (showNav) AppBottomBar(current: tab),
          ],
        ),
      ),
    );
  }
}

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, this.current});
  final NavTab? current;

  void _go(BuildContext context, NavTab t) {
    if (t == current) return;
    final nav = Navigator.of(context);
    if (t == NavTab.inicio) {
      nav.popUntil((r) => r.settings.name == Routes.menu);
    } else {
      // Mantiene el menú como base de la pila: «atrás» siempre vuelve a él.
      nav.pushNamedAndRemoveUntil(
          t.route, (r) => r.settings.name == Routes.menu);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.sageLine)),
      ),
      child: Row(
        children: [
          for (final t in NavTab.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: t == current,
                label: t.label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _go(context, t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color:
                          t == current ? AppColors.sageSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(t.icon,
                            size: scaled(context, 24),
                            color: t == current
                                ? AppColors.forest
                                : AppColors.muted),
                        const SizedBox(height: 2),
                        // Se ajusta al ancho para que la palabra no se corte.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                          t.label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: t == current
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: t == current
                                ? AppColors.forest
                                : AppColors.muted,
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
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
import 'listen_button.dart';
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

    // Con letra grande: botones a lo ancho, uno debajo de otro.
    final lista = usarLista(context);
    Widget quick(IconData icon, String label, String route) => lista
        ? Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              onTap: () => Navigator.pushNamed(context, route),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(icon,
                      color: AppColors.forest, size: scaled(context, 26)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.muted),
                ],
              ),
            ),
          )
        : Expanded(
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
        // Asistente de voz: lee el resumen del día.
        const SizedBox(height: 12),
        ListenButton(label: 'Escuchar resumen', texto: s.resumenEnVoz),
        if (accesos.isNotEmpty) ...[
          const _SectionTitle('Accesos rápidos'),
          if (lista)
            ...accesos
          else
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

/// Grupo de indicadores: en fila con letra normal, en lista con letra grande.
class _MetricGroup extends StatelessWidget {
  const _MetricGroup({required this.children});
  final List<_Metric> children;

  @override
  Widget build(BuildContext context) {
    if (usarLista(context)) {
      return Column(
        children: [
          for (final m in children)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: m),
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: children[i]),
        ],
      ],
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
    // Letra grande: renglón a lo ancho (ícono · nombre · valor).
    if (usarLista(context)) {
      return SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon,
                size: scaled(context, 24), color: color ?? AppColors.forest),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 14, color: AppColors.muted)),
            ),
            const SizedBox(width: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.forestDark)),
          ],
        ),
      );
    }
    return SizedBox(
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
        _MetricGroup(
          children: [
            _Metric(
              'Última glucosa',
              last == null ? '—' : '${last.value}',
              Icons.water_drop_outlined,
              color: fuera ? AppColors.danger : null,
            ),
            _Metric('Tomas pendientes', '$pendientes',
                Icons.medication_outlined,
                color: pendientes > 0 ? AppColors.amber : null),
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
        _MetricGroup(
          children: [
            _Metric('Promedio mg/dL', avg, Icons.trending_flat),
            _Metric('En rango', pct, Icons.verified_outlined),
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

Escribir 'lib\widgets\form_fields.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';
import 'cards.dart';

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
      );
}

/// Fila de opciones que se desliza hacia los lados (para filtros).
/// Con letra grande no ocupa media pantalla.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class ChoiceChipTile extends StatelessWidget {
  const ChoiceChipTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check,
                    size: scaled(context, 16), color: AppColors.forest),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.forest : AppColors.ink,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de texto con icono, estilo de los formularios del diagrama.
class IconTextField extends StatelessWidget {
  const IconTextField({
    super.key,
    required this.controller,
    required this.icon,
    this.hint,
    this.textCapitalization = TextCapitalization.sentences,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.obscureText = false,
    this.suffix,
    this.keyboardType,
    this.enabled = true,
    this.autofillHints,
  });
  final TextEditingController controller;
  final IconData icon;
  final String? hint;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final bool obscureText;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 2,
        errorText: errorText,
        errorMaxLines: 3,
        prefixIcon:
            Icon(icon, size: scaled(context, 20), color: AppColors.forest),
        suffixIcon: suffix,
        filled: true,
        fillColor: enabled ? Colors.white : AppColors.sageSoft,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: border(AppColors.sageLine),
        disabledBorder: border(AppColors.sageLine),
        focusedBorder: border(AppColors.forest, 1.8),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 1.8),
      ),
    );
  }
}

/// Campo que abre un selector (fecha, hora…) al tocarlo.
class PickerField extends StatelessWidget {
  const PickerField(
      {super.key, required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: scaled(context, 18), color: AppColors.forest),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

/// Mensaje de error en línea (formularios).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger)),
            ),
          ],
        ),
      ),
    );
  }
}


/// Selector de días de la semana: botones grandes, y «Todos los días» para
/// marcar todos de una vez.
class DaysPicker extends StatelessWidget {
  const DaysPicker({super.key, required this.selected, required this.onChanged});
  final Set<int> selected; // 1 = lunes … 7 = domingo
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChipTile(
          label: 'Todos los días',
          selected: selected.length == 7,
          onTap: () => onChanged({1, 2, 3, 4, 5, 6, 7}),
        ),
        for (var d = 1; d <= 7; d++)
          ChoiceChipTile(
            label: weekdayNames[d - 1],
            selected: selected.contains(d),
            onTap: () {
              final next = {...selected};
              if (!next.remove(d)) next.add(d);
              onChanged(next);
            },
          ),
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

Escribir 'lib\widgets\listen_button.dart' @'
import 'package:flutter/material.dart';

import '../theme.dart';
import '../voz.dart';

/// Botón «Escuchar» que lee un texto en voz alta.
class ListenButton extends StatelessWidget {
  const ListenButton({super.key, required this.texto, this.label = 'Escuchar'});

  /// Función que arma el texto en el momento de tocar el botón.
  final String Function() texto;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Voz.decir(texto()),
        icon: Icon(Icons.volume_up_rounded, size: scaled(context, 24)),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.forest,
          side: const BorderSide(color: AppColors.sage),
        ),
      ),
    );
  }
}
'@

Escribir 'lib\widgets\simple_pickers.dart' @'
import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';
import 'buttons.dart';
import 'cards.dart';

// Selectores de hora y fecha sencillos, pensados para adultos mayores:
// botones grandes de «+» y «−», opciones rápidas y nada de relojes ni
// calendarios complicados.

/// Muestra el selector de hora sencillo. Devuelve `null` si se cancela.
Future<TimeOfDay?> pickSimpleTime(BuildContext context, TimeOfDay initial) {
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.bg,
    builder: (_) => _TimeSheet(initial: initial),
  );
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.initial});
  final TimeOfDay initial;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _hour12; // 1 a 12
  late int _minute; // 0 a 59
  late bool _pm;

  static const _rapidas = [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 12, minute: 0),
    TimeOfDay(hour: 14, minute: 0),
    TimeOfDay(hour: 18, minute: 0),
    TimeOfDay(hour: 20, minute: 0),
    TimeOfDay(hour: 22, minute: 0),
  ];

  @override
  void initState() {
    super.initState();
    _set(widget.initial);
  }

  void _set(TimeOfDay t) {
    _hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    _minute = t.minute;
    _pm = t.period == DayPeriod.pm;
  }

  TimeOfDay get _time =>
      TimeOfDay(hour: _hour12 % 12 + (_pm ? 12 : 0), minute: _minute);

  // Los minutos avanzan de 5 en 5.
  void _minUp() => _minute = ((_minute ~/ 5) + 1) * 5 % 60;
  void _minDown() =>
      _minute = _minute % 5 != 0 ? _minute - _minute % 5 : (_minute + 55) % 60;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Elegir hora',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            // Hora elegida, en grande.
            Semantics(
              liveRegion: true,
              child: Text(fmtTime(_time),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: AppColors.forestDark)),
            ),
            const SizedBox(height: 12),
            _Stepper(
              label: 'Hora',
              value: '$_hour12',
              onMinus: () =>
                  setState(() => _hour12 = _hour12 == 1 ? 12 : _hour12 - 1),
              onPlus: () =>
                  setState(() => _hour12 = _hour12 == 12 ? 1 : _hour12 + 1),
            ),
            const SizedBox(height: 10),
            _Stepper(
              label: 'Minutos',
              value: _minute.toString().padLeft(2, '0'),
              onMinus: () => setState(_minDown),
              onPlus: () => setState(_minUp),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Toggle(
                    label: 'Mañana\n(a. m.)',
                    icon: Icons.wb_sunny_outlined,
                    selected: !_pm,
                    onTap: () => setState(() => _pm = false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Toggle(
                    label: 'Tarde o noche\n(p. m.)',
                    icon: Icons.nightlight_outlined,
                    selected: _pm,
                    onTap: () => setState(() => _pm = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Horas comunes',
                style: TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.muted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _rapidas)
                  ActionChip(
                    label: Text(fmtTime(t)),
                    onPressed: () => setState(() => _set(t)),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Aceptar',
              icon: Icons.check,
              onPressed: () => Navigator.pop(context, _time),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renglón con botones grandes de «−» y «+».
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });
  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final btn = scaled(context, 56);
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          SizedBox(
            width: btn,
            height: btn,
            child: IconButton.filledTonal(
              tooltip: 'Menos',
              onPressed: onMinus,
              icon: const Icon(Icons.remove),
            ),
          ),
          SizedBox(
            width: scaled(context, 64),
            child: Text(value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
          ),
          SizedBox(
            width: btn,
            height: btn,
            child: IconButton.filledTonal(
              tooltip: 'Más',
              onPressed: onPlus,
              icon: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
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
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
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
              Icon(icon,
                  color: selected ? AppColors.forest : AppColors.muted),
              const SizedBox(height: 4),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.forest : AppColors.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selector de fecha sencillo: opciones rápidas («Hoy», «Ayer», «Mañana»…)
/// y, solo si hace falta, el calendario. Devuelve `null` si se cancela.
Future<DateTime?> pickSimpleDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) async {
  final hoy = dateOnly(DateTime.now());
  final opciones = <DateTime>[
    for (final d in [-2, -1, 0, 1, 2]) hoy.add(Duration(days: d)),
  ]
      .where((d) => !d.isBefore(dateOnly(first)) && !d.isAfter(dateOnly(last)))
      .toList();

  final elegido = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Elegir día',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final d in opciones)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  onTap: () => Navigator.pop(ctx, d),
                  color: isSameDay(d, initial)
                      ? AppColors.sageSoft
                      : Colors.white,
                  borderColor: isSameDay(d, initial)
                      ? AppColors.forest
                      : AppColors.sageLine,
                  child: Row(
                    children: [
                      const Icon(Icons.event_outlined,
                          color: AppColors.forest),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(relativeDay(d),
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                      ),
                      Text(shortDate(d),
                          style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'calendario'),
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Otro día'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    ),
  );

  if (elegido is DateTime) return elegido;
  if (elegido == 'calendario' && context.mounted) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
  }
  return null;
}

/// Fecha de nacimiento: se escribe (dd/mm/aaaa) en vez de buscar en un
/// calendario muchos años atrás.
Future<DateTime?> pickBirthDate(BuildContext context, DateTime? initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialEntryMode: DatePickerEntryMode.input,
    initialDate: initial ?? DateTime(now.year - 60, 1, 1),
    firstDate: DateTime(1900),
    lastDate: now,
    helpText: 'Fecha de nacimiento',
    fieldHintText: 'dd/mm/aaaa',
  );
}
'@

Escribir 'lib\widgets\widgets.dart' @'
// Punto único de importación de los widgets reutilizables.
export 'buttons.dart';
export 'cards.dart';
export 'emergency_button.dart';
export 'form_fields.dart';
export 'images.dart';
export 'layout.dart';
export 'listen_button.dart';
export 'nav_scaffold.dart';
export 'role_dashboard.dart';
export 'simple_pickers.dart';
export 'trend_chart.dart';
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
        <!-- Asistente de voz (lectura en voz alta) -->
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE"/>
        </intent>
    </queries>
</manifest>
'@

Write-Host ''
Write-Host 'Listo. Ejecuta flutter run (o presiona R si ya estaba corriendo)' -ForegroundColor Cyan
