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
