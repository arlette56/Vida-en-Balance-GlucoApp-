# Vida en Balance: minutos de 1 en 1 en el selector de hora.
# Ejecutar desde la carpeta del proyecto (donde esta pubspec.yaml):
#   powershell -ExecutionPolicy Bypass -File .\minutos_de_uno.ps1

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







Escribir 'lib\widgets\simple_pickers.dart' @'
import 'dart:async';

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

  // Los minutos avanzan de 1 en 1 (manteniendo presionado avanzan rápido).
  void _minUp() => _minute = (_minute + 1) % 60;
  void _minDown() => _minute = (_minute + 59) % 60;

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
/// Un toque cambia de 1 en 1; si se mantiene presionado, avanza solo.
class _Stepper extends StatefulWidget {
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
  State<_Stepper> createState() => _StepperState();
}

class _StepperState extends State<_Stepper> {
  Timer? _timer;

  void _startHold(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 120), (_) => action());
  }

  void _stopHold() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopHold();
    super.dispose();
  }

  Widget _button(String tooltip, IconData icon, VoidCallback action) {
    final size = scaled(context, 56);
    return GestureDetector(
      onLongPressStart: (_) => _startHold(action),
      onLongPressEnd: (_) => _stopHold(),
      onLongPressCancel: _stopHold,
      child: SizedBox(
        width: size,
        height: size,
        child: IconButton.filledTonal(
          tooltip: tooltip,
          onPressed: action,
          icon: Icon(icon),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(widget.label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          _button('Menos', Icons.remove, widget.onMinus),
          SizedBox(
            width: scaled(context, 64),
            child: Text(widget.value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
          ),
          _button('Más', Icons.add, widget.onPlus),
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

Write-Host ''
Write-Host 'Listo. Presiona R en flutter run o ejecuta flutter run' -ForegroundColor Cyan
