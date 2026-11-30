import 'package:flutter/material.dart';

import '../theme.dart';
import '../voz.dart';

/// Botón «Escuchar» que lee un texto en voz alta.
class ListenButton extends StatelessWidget {
  const ListenButton({super.key, required this.texto, this.label = 'Escuchar'});

  /// Función que arma el texto en el momento de tocar el botón.
  final String Function() texto;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Voz.decir(texto()),
        icon: Icon(Icons.volume_up_rounded, size: scaled(context, 24)),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.forest,
          side: const BorderSide(color: AppColors.sage),
        ),
      ),
    );
  }
}
