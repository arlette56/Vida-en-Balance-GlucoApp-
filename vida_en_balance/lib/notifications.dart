import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart' show Reminder;

/// Recordatorio que se va a programar + el texto que se mostrará.
class ReminderNotice {
  const ReminderNotice(this.reminder, this.body);
  final Reminder reminder;
  final String body;
}

/// Notificaciones locales del teléfono para los recordatorios.
///
/// Por privacidad, la notificación solo dice el TIPO de recordatorio
/// («Tomar medicamento», «Medir glucosa»…), nunca valores ni nombres de
/// medicamentos.
class Notificaciones {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios',
      channelDescription: 'Medicamentos, glucosa y citas médicas',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  /// Se llama una vez al abrir la app (en main.dart).
  static Future<void> init() async {
    try {
      tz.initializeTimeZones();
      try {
        final zona = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zona.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('America/Mexico_City'));
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (_) {
      // En plataformas sin notificaciones (web, escritorio) la app sigue igual.
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Pide permiso para mostrar notificaciones (Android 13+ e iOS).
  static Future<void> requestPermission() async {
    if (!_ready) return;
    await _android?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Notificación inmediata (botón «Probar notificación» de Ajustes).
  static Future<void> showTest() async {
    if (!_ready) return;
    await _plugin.show(
      id: 999999,
      title: 'Vida en Balance',
      body: 'Así se verán tus recordatorios.',
      notificationDetails: _details,
    );
  }

  static Future<void> cancelAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  /// Borra las notificaciones programadas y vuelve a programar todas.
  /// Es la forma más sencilla de mantenerlas al día después de cualquier
  /// cambio en los recordatorios.
  static Future<void> scheduleAll(List<ReminderNotice> notices) async {
    if (!_ready) return;
    await _plugin.cancelAll();

    final exact = await _android?.canScheduleExactNotifications() ?? true;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = tz.TZDateTime.now(tz.local);
    var nextId = 1;

    Future<void> add(tz.TZDateTime when, String title, String body,
        DateTimeComponents? repeat) {
      return _plugin.zonedSchedule(
        id: nextId++,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: mode,
        matchDateTimeComponents: repeat,
      );
    }

    for (final n in notices) {
      final r = n.reminder;
      if (!r.active) continue;
      final title = r.kind.defaultTitle;

      if (!r.daily) {
        // Una sola vez, en su fecha y hora.
        if (r.completed) continue;
        final when = tz.TZDateTime(tz.local, r.date.year, r.date.month,
            r.date.day, r.time.hour, r.time.minute);
        if (when.isAfter(now)) await add(when, title, n.body, null);
      } else if (r.weekdays == null) {
        // Todos los días a la misma hora.
        await add(_next(now, r.time.hour, r.time.minute, null), title, n.body,
            DateTimeComponents.time);
      } else {
        // Solo ciertos días: una notificación semanal por cada día.
        for (final day in r.weekdays!) {
          await add(_next(now, r.time.hour, r.time.minute, day), title,
              n.body, DateTimeComponents.dayOfWeekAndTime);
        }
      }
    }
  }

  /// Próxima fecha con esa hora (y ese día de la semana, si se indica).
  static tz.TZDateTime _next(
      tz.TZDateTime now, int hour, int minute, int? weekday) {
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (!d.isAfter(now) || (weekday != null && d.weekday != weekday)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }
}
