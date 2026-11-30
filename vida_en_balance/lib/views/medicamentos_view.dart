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
