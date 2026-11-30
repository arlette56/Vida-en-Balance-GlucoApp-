import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SupabaseClient;

import 'format.dart';
import 'models.dart';
import 'state.dart' show PatientData;

/// Lectura y escritura de los datos de salud y del catálogo en Supabase.
/// Cada método corresponde a una tabla (ver supabase/esquema.sql).
class Database {
  SupabaseClient get _db => Supabase.instance.client;

  // ───────── Cargar ─────────

  /// Trae todos los datos de un cliente.
  Future<PatientData> loadPatient(int id) async {
    final res = await Future.wait([
      _db.from('glucosas').select().eq('paciente_id', id).order('fecha', ascending: false),
      _db.from('medicamentos').select().eq('paciente_id', id).order('hora'),
      _db.from('tomas').select().eq('paciente_id', id).order('fecha', ascending: false),
      _db.from('recordatorios').select().eq('paciente_id', id).order('fecha').order('hora'),
      _db.from('alimentos_consumidos').select().eq('paciente_id', id).order('fecha', ascending: false),
    ]);

    final intakes = [for (final r in res[2]) _intake(r)];
    final meds = [for (final r in res[1]) _med(r)];
    // «Tomado hoy» / «No tomado hoy» sale de las tomas de hoy.
    for (final m in meds) {
      for (final i in intakes) {
        if (i.medicationId == m.id && isSameDay(i.at, DateTime.now())) {
          m.taken = i.taken;
          m.skipped = !i.taken;
          break;
        }
      }
    }

    return PatientData(
      readings: [for (final r in res[0]) _reading(r)],
      meds: meds,
      intakes: intakes,
      reminders: [for (final r in res[3]) _reminder(r)],
      foodLogs: [for (final r in res[4]) _foodLog(r)],
    );
  }

  /// Trae el catálogo de alimentación (común para todos).
  Future<(List<FoodRecommendation>, List<FoodItem>)> loadCatalog() async {
    final recRows = await _db.from('recomendaciones').select().order('id');
    final foodRows = await _db.from('alimentos').select().order('id');
    final recs = [
      for (final r in recRows)
        FoodRecommendation(
          id: r['id'],
          categoria: r['categoria'],
          descripcion: r['descripcion'],
          restringida: r['restringida'],
        ),
    ];
    final foods = <FoodItem>[];
    for (final f in foodRows) {
      final rec = recs.where((r) => r.id == f['recomendacion_id']).firstOrNull;
      if (rec == null) continue;
      foods.add(FoodItem(
        id: f['id'],
        nombre: f['nombre'],
        categoria: f['categoria'],
        descripcion: f['descripcion'],
        recomendacion: rec,
      ));
    }
    return (recs, foods);
  }

  // ───────── Guardar (insertar o actualizar) ─────────

  Future<void> saveReading(GlucoseReading r) =>
      _db.from('glucosas').upsert({
        'id': r.id,
        'paciente_id': r.patientId,
        'valor': r.value,
        'momento': r.moment.name,
        'fecha': r.at.toUtc().toIso8601String(),
        'unidad': r.unit,
        'rango_min': r.targetMin,
        'rango_max': r.targetMax,
        'notas': r.notes,
      });

  Future<void> saveMed(Medication m, int patientId) =>
      _db.from('medicamentos').upsert({
        'id': m.id,
        'paciente_id': patientId,
        'nombre': m.name,
        'dosis': m.dose,
        'cuando': m.when,
        'hora': _time(m.time),
        'dias': m.days.toList()..sort(),
        'activo': m.active,
      });

  Future<void> saveIntake(MedicationIntake i) => _db.from('tomas').insert({
        'id': i.id,
        'paciente_id': i.patientId,
        'medicamento_id': i.medicationId,
        'medicamento_nombre': i.medicationName,
        'fecha': i.at.toUtc().toIso8601String(),
        'tomado': i.taken,
      });

  Future<void> saveReminder(Reminder r, int patientId) =>
      _db.from('recordatorios').upsert({
        'id': r.id,
        'paciente_id': patientId,
        'tipo': r.kind.name,
        'titulo': r.title,
        'hora': _time(r.time),
        'fecha': _date(r.date),
        'diario': r.daily,
        'activo': r.active,
        'completado': r.completed,
        'medicamento_id': r.medicationId,
        'dias': r.weekdays == null ? null : (r.weekdays!.toList()..sort()),
      });

  Future<void> saveFoodLog(FoodLog f) =>
      _db.from('alimentos_consumidos').insert({
        'id': f.id,
        'paciente_id': f.patientId,
        'nombre': f.nombre,
        'comida': f.meal.name,
        'fecha': f.at.toUtc().toIso8601String(),
        'restringido': f.restringido,
      });

  Future<void> saveRecommendation(FoodRecommendation r) =>
      _db.from('recomendaciones').upsert({
        'id': r.id,
        'categoria': r.categoria,
        'descripcion': r.descripcion,
        'restringida': r.restringida,
      });

  Future<void> saveFood(FoodItem f) => _db.from('alimentos').upsert({
        'id': f.id,
        'nombre': f.nombre,
        'categoria': f.categoria,
        'descripcion': f.descripcion,
        'recomendacion_id': f.recomendacion.id,
      });

  Future<void> deleteFood(String id) =>
      _db.from('alimentos').delete().eq('id', id);

  Future<void> deleteRecommendation(String id) =>
      _db.from('recomendaciones').delete().eq('id', id);

  // ───────── De fila (Map) a modelo ─────────

  GlucoseReading _reading(Map<String, dynamic> r) => GlucoseReading(
        r['valor'],
        GlucoseMoment.values.byName(r['momento']),
        DateTime.parse(r['fecha']).toLocal(),
        id: r['id'],
        patientId: r['paciente_id'],
        unit: r['unidad'],
        targetMin: r['rango_min'],
        targetMax: r['rango_max'],
        notes: r['notas'] ?? '',
      );

  Medication _med(Map<String, dynamic> r) => Medication(
        id: r['id'],
        name: r['nombre'],
        dose: r['dosis'],
        when: r['cuando'] ?? '',
        time: _parseTime(r['hora']),
        active: r['activo'],
        days: {for (final d in r['dias'] as List) d as int},
      );

  MedicationIntake _intake(Map<String, dynamic> r) => MedicationIntake(
        id: r['id'],
        patientId: r['paciente_id'],
        medicationId: r['medicamento_id'],
        medicationName: r['medicamento_nombre'],
        at: DateTime.parse(r['fecha']).toLocal(),
        taken: r['tomado'],
      );

  Reminder _reminder(Map<String, dynamic> r) => Reminder(
        id: r['id'],
        kind: ReminderKind.values.byName(r['tipo']),
        title: r['titulo'],
        time: _parseTime(r['hora']),
        date: DateTime.parse(r['fecha']),
        daily: r['diario'],
        active: r['activo'],
        completed: r['completado'],
        medicationId: r['medicamento_id'],
        weekdays: r['dias'] == null
            ? null
            : {for (final d in r['dias'] as List) d as int},
      );

  FoodLog _foodLog(Map<String, dynamic> r) => FoodLog(
        id: r['id'],
        patientId: r['paciente_id'],
        nombre: r['nombre'],
        meal: FoodMeal.values.byName(r['comida']),
        at: DateTime.parse(r['fecha']).toLocal(),
        restringido: r['restringido'],
      );

  // ───────── Fechas y horas ─────────

  String _time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay _parseTime(String s) {
    final p = s.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
