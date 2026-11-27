import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';

/// Barras con el promedio diario de glucosa de los últimos 7 días y una
/// línea de referencia en el límite superior del rango objetivo.
class GlucoseTrendChart extends StatelessWidget {
  const GlucoseTrendChart(
      {super.key, required this.data, required this.limit});
  final List<MapEntry<DateTime, double>> data;
  final int limit; // límite superior del rango objetivo del cliente

  static const _top = 180.0; // escala vertical (mg/dL)
  static const _height = 130.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: _height,
          child: Stack(
            children: [
              // Línea de referencia (130 mg/dL)
              Positioned(
                left: 0,
                right: 0,
                bottom: _height * limit / _top,
                child: Row(
                  children: [
                    Text('Referencia $limit',
                        style: const TextStyle(fontSize: 9, color: AppColors.muted)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Container(height: 1, color: AppColors.sageLine)),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < data.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (i == data.length - 1 && data[i].value > 0)
                              Text(data[i].value.round().toString(),
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.forest)),
                            Container(
                              height: (data[i].value / _top).clamp(0.0, 1.0) *
                                  (_height - 14),
                              decoration: BoxDecoration(
                                color: i == data.length - 1
                                    ? AppColors.forest
                                    : AppColors.sage,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final e in data)
              Expanded(
                child: Text(shortDay(e.key),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.muted)),
              ),
          ],
        ),
      ],
    );
  }
}
