import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vida_en_balance/format.dart';
import 'package:vida_en_balance/state.dart';

void main() {
  group('Autenticación', () {
    test('inicia sesión con una cuenta demo', () async {
      final s = AppState();
      expect(await s.signIn('cliente@demo.com', 'Demo1234'), isNull);
      expect(s.isSignedIn, isTrue);
      expect(s.user!.role, UserRole.cliente);
    });

    test('rechaza contraseña incorrecta', () async {
      final s = AppState();
      expect(await s.signIn('cliente@demo.com', 'mala'), isNotNull);
      expect(s.isSignedIn, isFalse);
    });

    test('valida contraseña y correo', () {
      expect(validatePassword('corta1'), isNotNull);
      expect(validatePassword('soloLetras'), isNotNull);
      expect(validatePassword('Segura123'), isNull);
      expect(isValidEmail('a@b.com'), isTrue);
      expect(isValidEmail('sin-arroba'), isFalse);
    });

    test('el registro de operador exige un código válido', () async {
      final s = AppState();
      final err = await s.register(
          nombre: 'Ana',
          correo: 'ana@test.com',
          password: 'Segura123',
          role: UserRole.operador,
          linkCode: 'X');
      expect(err, isNotNull);
    });
  });

  group('Roles y estado', () {
    test('cada rol ve los mismos datos del cliente', () async {
      final s = AppState();
      await s.signIn('operador@demo.com', 'Demo1234');
      final antes = s.readings.length;
      s.addReading(100, GlucoseMoment.ayunas);
      expect(s.readings.length, antes + 1);
    });

    test('el administrador no puede registrar glucosa', () async {
      final s = AppState();
      await s.signIn('admin@demo.com', 'Demo1234');
      expect(() => s.addReading(100, GlucoseMoment.ayunas), throwsStateError);
    });

    test('un cliente nuevo empieza con listas vacías', () async {
      final s = AppState();
      await s.register(
          nombre: 'Nuevo',
          correo: 'nuevo@test.com',
          password: 'Segura123',
          role: UserRole.cliente);
      expect(s.readings, isEmpty);
      expect(s.meds, isEmpty);
      expect(s.reminders, isEmpty);
    });
  });
  group('Observaciones del modelo', () {
    test('la glucosa guarda unidad y rango objetivo vigentes', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      expect(s.setTargetRange(80, 140), isNull);
      final r = s.addReading(150, GlucoseMoment.ayunas);
      expect(r.unit, 'mg/dL');
      expect(r.targetMin, 80);
      expect(r.targetMax, 140);
      expect(r.isHigh, isTrue);
      expect(r.outOfRange, isTrue);
    });

    test('el rango objetivo se valida', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      expect(s.setTargetRange(130, 100), isNotNull);
      expect(s.setTargetRange(10, 130), isNotNull);
      expect(s.setTargetRange(70, 500), isNotNull);
      expect(s.setTargetRange(70, 130), isNull);
    });

    test('el operador no puede cambiar el rango', () async {
      final s = AppState();
      await s.signIn('operador@demo.com', 'Demo1234');
      expect(() => s.setTargetRange(80, 140), throwsStateError);
    });

    test('la toma queda ligada al cliente y al medicamento', () async {
      final s = AppState();
      await s.signIn('operador@demo.com', 'Demo1234');
      final antes = s.intakes.length;
      final med = s.meds.firstWhere((m) => m.pending);
      s.takeMed(med);
      final toma = s.intakes.first;
      expect(s.intakes.length, antes + 1);
      expect(toma.patientId, s.user!.dataOwnerId);
      expect(toma.medicationId, med.id);
      expect(toma.taken, isTrue);
    });

    test('se puede indicar que no se tomó y se conserva', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final med = s.meds.firstWhere((m) => m.pending);
      s.skipMed(med);
      expect(med.skipped, isTrue);
      expect(s.intakes.first.taken, isFalse);
      expect(s.nextMed == med, isFalse);
    });

    test('el historial junta glucosas y tomas en orden cronológico', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final todo = s.history();
      expect(todo.length, s.readings.length + s.intakes.length);
      for (var i = 1; i < todo.length; i++) {
        expect(todo[i - 1].at.isBefore(todo[i].at), isFalse);
      }
      expect(todo.every((e) => e.patientId == s.user!.dataOwnerId), isTrue);
      expect(s.history(HistoryFilter.glucosa).every((e) => e.reading != null),
          isTrue);
      expect(s.history(HistoryFilter.tomas).every((e) => e.intake != null),
          isTrue);
    });

    test('un cliente nuevo tiene historial vacío', () async {
      final s = AppState();
      await s.register(
          nombre: 'Nuevo',
          correo: 'nuevo2@test.com',
          password: 'Segura123',
          role: UserRole.cliente);
      expect(s.history(), isEmpty);
    });

    test('el mensaje motivacional es global y siempre válido', () {
      final s = AppState();
      expect(s.messageIndex, inInclusiveRange(0, motivationalMessages.length - 1));
      expect(motivationalMessages.every((m) => m.isGlobal), isTrue);
      expect(motivationalMessages.map((m) => m.text).contains(s.message),
          isTrue);
    });
  });

  group('Alimentos y medicamentos', () {
    test('el administrador registra lo que comió el cliente', () async {
      final s = AppState();
      await s.signIn('admin@demo.com', 'Demo1234');
      final antes = s.foodLogs.length;
      s.addFoodLog('Pan dulce y galletas', FoodMeal.cena);
      expect(s.foodLogs.length, antes + 1);
      expect(s.foodLogs.first.restringido, isTrue);
      expect(s.foodLogs.first.patientId, s.user!.dataOwnerId);
    });

    test('cliente y operador no modifican la alimentación', () async {
      for (final correo in ['cliente@demo.com', 'operador@demo.com']) {
        final s = AppState();
        await s.signIn(correo, 'Demo1234');
        expect(() => s.addFoodLog('Avena', FoodMeal.desayuno), throwsStateError);
        expect(
            () => s.addFood('Avena', recomendacion: s.recommendations.first),
            throwsStateError);
        expect(
            () => s.addRecommendation(
                categoria: 'Otros', descripcion: 'x', restringida: false),
            throwsStateError);
      }
    });

    test('un mismo medicamento se puede agregar en varios horarios', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final antes = s.meds.length;
      for (var i = 0; i < 3; i++) {
        s.addMed(Medication(
            id: 'x$i',
            name: 'Prueba',
            dose: '5 mg',
            when: '',
            time: TimeOfDay(hour: 8 + i * 6, minute: 0)));
      }
      expect(s.meds.length, antes + 3);
    });
  });

  group('Varios clientes por cuenta', () {
    test('operador y administrador demo ven a dos clientes', () async {
      for (final correo in ['operador@demo.com', 'admin@demo.com']) {
        final s = AppState();
        await s.signIn(correo, 'Demo1234');
        expect(s.patients.length, 2);
      }
    });

    test('cambiar de cliente cambia los datos que se ven', () async {
      final s = AppState();
      await s.signIn('operador@demo.com', 'Demo1234');
      final primero = s.patient!.id;
      final lecturas = s.readings.length;
      final otro = s.patients.firstWhere((p) => p.id != primero);
      s.selectPatient(otro.id);
      expect(s.patient!.id, otro.id);
      expect(s.readings.length, isNot(lecturas));
    });

    test('se puede vincular otro cliente con su código', () async {
      final s = AppState();
      await s.register(
          nombre: 'Cuidadora',
          correo: 'cuidadora@test.com',
          password: 'Segura123',
          role: UserRole.operador,
          linkCode: 'VIDA-2026');
      expect(s.patients.length, 1);
      expect(await s.linkPatient('VIDA-2027'), isNull);
      expect(s.patients.length, 2);
      expect(await s.linkPatient('VIDA-2027'), isNotNull); // ya vinculado
      expect(await s.linkPatient('MALO'), isNotNull);
    });

    test('el cliente solo se ve a sí mismo', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      expect(s.patients.length, 1);
    });
  });

  group('Pantallas obligatorias', () {
    test('la glucosa guarda observaciones y fecha elegida', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final ayer = DateTime.now().subtract(const Duration(days: 1));
      final r = s.addReading(120, GlucoseMoment.ayunas,
          at: ayer, notes: '  Me sentía bien ');
      expect(r.notes, 'Me sentía bien');
      expect(s.readings.contains(r), isTrue);
      // La lista queda ordenada de la más reciente a la más antigua.
      for (var i = 1; i < s.readings.length; i++) {
        expect(s.readings[i - 1].at.isBefore(s.readings[i].at), isFalse);
      }
    });

    test('no se aceptan fechas futuras', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final futuro = DateTime.now().add(const Duration(days: 2));
      expect(() => s.addReading(100, GlucoseMoment.ayunas, at: futuro),
          throwsArgumentError);
    });

    test('se puede corregir un registro de glucosa', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final r = s.addReading(100, GlucoseMoment.ayunas);
      final n = s.readings.length;
      final nuevo = s.updateReading(r,
          value: 105,
          moment: GlucoseMoment.antesDeDormir,
          at: r.at,
          notes: 'corregido');
      expect(s.readings.length, n);
      expect(s.readings.contains(r), isFalse);
      expect(nuevo.value, 105);
      expect(nuevo.targetMax, r.targetMax);
    });

    test('el historial se filtra por fecha y por momento', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final hoy = DateTime.now();
      expect(s.history(HistoryFilter.todo, hoy).every((e) => isToday(e.at, hoy)),
          isTrue);
      final ayunas = s.history(HistoryFilter.glucosa, null, GlucoseMoment.ayunas);
      expect(ayunas.every((e) => e.reading!.moment == GlucoseMoment.ayunas),
          isTrue);
    });

    test('desactivar un medicamento conserva su historial de tomas', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final med = s.meds.firstWhere((m) => m.pending);
      s.takeMed(med);
      final tomas = s.intakes.length;
      s.setMedActive(med, false);
      expect(med.active, isFalse);
      expect(s.intakes.length, tomas);
      expect(s.activeMeds.contains(med), isFalse);
      expect(s.nextMed == med, isFalse);
    });

    test('se puede editar un medicamento', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final med = s.meds.first;
      s.updateMed(med,
          name: 'Nuevo',
          dose: '10 mg',
          when: 'con la cena',
          time: const TimeOfDay(hour: 21, minute: 0));
      expect(med.name, 'Nuevo');
      expect(med.time.hour, 21);
    });

    test('el operador no puede editar ni desactivar medicamentos', () async {
      final s = AppState();
      await s.signIn('operador@demo.com', 'Demo1234');
      final med = s.meds.first;
      expect(() => s.setMedActive(med, false), throwsStateError);
    });

    test('se puede completar y editar un recordatorio', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final r = s.reminders.first;
      s.completeReminder(r, true);
      expect(r.completed, isTrue);
      s.updateReminder(r,
          kind: r.kind,
          title: 'Otro título',
          time: r.time,
          date: r.date,
          daily: false);
      expect(r.title, 'Otro título');
      expect(r.daily, isFalse);
    });

    test('los alimentos tienen categoría y se pueden filtrar', () {
      final s = AppState();
      expect(s.foods.every((f) => foodCategories.contains(f.categoria)), isTrue);
      expect(s.foods.where((f) => f.categoria == 'Bebidas').length, 2);
    });

    test('el tema y el tamaño de texto del registro se guardan', () async {
      final s = AppState();
      await s.register(
          nombre: 'Tema',
          correo: 'tema@test.com',
          password: 'Segura123',
          role: UserRole.cliente,
          textSize: TextSizeOption.muyGrande);
      expect(s.textSize, TextSizeOption.muyGrande);
      s.setTheme(ThemeOption.oscuro);
      expect(s.theme, ThemeOption.oscuro);
    });
  });

  group('Recordatorios vinculados a medicamentos', () {
    test('un recordatorio de medicamento sigue al medicamento', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final r = s.reminders.firstWhere((r) => r.medicationId != null);
      final med = s.medById(r.medicationId!)!;
      s.updateMed(med,
          name: 'Nuevo',
          dose: med.dose,
          when: med.when,
          time: const TimeOfDay(hour: 15, minute: 30));
      expect(r.title, 'Tomar Nuevo');
      expect(r.time.hour, 15);
      s.setMedActive(med, false);
      expect(r.active, isFalse);
      s.setMedActive(med, true);
      expect(r.active, isTrue);
    });
  });

  group('Días de la semana', () {
    test('un medicamento que hoy no toca no queda pendiente', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final med = s.meds.firstWhere((m) => m.pending);
      final otros = {1, 2, 3, 4, 5, 6, 7}..remove(DateTime.now().weekday);
      s.updateMed(med,
          name: med.name, dose: med.dose, when: med.when, time: med.time,
          days: otros);
      expect(med.takesToday, isFalse);
      expect(med.pending, isFalse);
      expect(s.todayMeds.contains(med), isFalse);
    });

    test('el recordatorio vinculado sigue los días del medicamento', () async {
      final s = AppState();
      await s.signIn('cliente@demo.com', 'Demo1234');
      final r = s.reminders.firstWhere((r) => r.medicationId != null);
      final med = s.medById(r.medicationId!)!;
      final otros = {1, 2, 3, 4, 5, 6, 7}..remove(DateTime.now().weekday);
      s.updateMed(med,
          name: med.name, dose: med.dose, when: med.when, time: med.time,
          days: otros);
      expect(r.isToday, isFalse);
      s.updateMed(med,
          name: med.name, dose: med.dose, when: med.when, time: med.time,
          days: {1, 2, 3, 4, 5, 6, 7});
      expect(r.isToday, isTrue);
    });

    test('las etiquetas de días se muestran bien', () {
      expect(weekdaysLabel({1, 2, 3, 4, 5, 6, 7}), 'Todos los días');
      expect(weekdaysLabel({5, 1, 3}), 'Lun, Mié, Vie');
    });
  });

  group('Recomendaciones y alimentos', () {
    test('cada alimento pertenece a una recomendación', () {
      final s = AppState();
      for (final f in s.foods) {
        expect(s.recommendations.contains(f.recomendacion), isTrue);
        expect(f.restringido, f.recomendacion.restringida);
      }
    });

    test('el administrador agrega una recomendación y un alimento', () async {
      final s = AppState();
      await s.signIn('admin@demo.com', 'Demo1234');
      s.addRecommendation(
          categoria: 'Otros', descripcion: 'Prueba', restringida: true);
      final rec = s.recommendations.last;
      expect(s.removeRecommendation(rec), isTrue); // aún sin alimentos
      s.addRecommendation(
          categoria: 'Otros', descripcion: 'Prueba', restringida: true);
      final rec2 = s.recommendations.last;
      s.addFood('Chocolate', recomendacion: rec2, categoria: 'Otros');
      expect(s.foodsOf(rec2).length, 1);
      expect(s.foods.last.restringido, isTrue);
      expect(s.removeRecommendation(rec2), isFalse); // tiene alimentos
    });
  });

  group('Sesión activa (Splash)', () {
    test('la sesión se recupera al abrir la app y se borra al salir', () async {
      SharedPreferences.setMockInitialValues({});
      final s = AppState();
      expect(await s.restoreSession(), isFalse); // sin sesión guardada
      await s.signIn('cliente@demo.com', 'Demo1234');

      final reabierta = AppState(); // la app se vuelve a abrir
      expect(await reabierta.restoreSession(), isTrue);
      expect(reabierta.user!.correo, 'cliente@demo.com');

      reabierta.signOut();
      await pumpEventQueue();
      expect(await AppState().restoreSession(), isFalse);
    });
  });
}

bool isToday(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
