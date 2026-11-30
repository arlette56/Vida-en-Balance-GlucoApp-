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
