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
