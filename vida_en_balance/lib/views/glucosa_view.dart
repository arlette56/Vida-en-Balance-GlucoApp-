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
