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
    final d = await showDatePicker(
      context: context,
      initialDate: _day ?? now,
      firstDate: DateTime(2000),
      lastDate: now,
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
                          width: 130,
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
                  height: 48,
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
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
