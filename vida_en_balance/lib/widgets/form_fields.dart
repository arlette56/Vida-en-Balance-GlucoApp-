import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';
import 'cards.dart';

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.muted)),
      );
}

/// Fila de opciones que se desliza hacia los lados (para filtros).
/// Con letra grande no ocupa media pantalla.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class ChoiceChipTile extends StatelessWidget {
  const ChoiceChipTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.sageSoft : Colors.white,
            border: Border.all(
              color: selected ? AppColors.forest : AppColors.sageLine,
              width: selected ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check,
                    size: scaled(context, 16), color: AppColors.forest),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.forest : AppColors.ink,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de texto con icono, estilo de los formularios del diagrama.
class IconTextField extends StatelessWidget {
  const IconTextField({
    super.key,
    required this.controller,
    required this.icon,
    this.hint,
    this.textCapitalization = TextCapitalization.sentences,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.obscureText = false,
    this.suffix,
    this.keyboardType,
    this.enabled = true,
    this.autofillHints,
  });
  final TextEditingController controller;
  final IconData icon;
  final String? hint;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final bool obscureText;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 2,
        errorText: errorText,
        errorMaxLines: 3,
        prefixIcon:
            Icon(icon, size: scaled(context, 20), color: AppColors.forest),
        suffixIcon: suffix,
        filled: true,
        fillColor: enabled ? Colors.white : AppColors.sageSoft,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: border(AppColors.sageLine),
        disabledBorder: border(AppColors.sageLine),
        focusedBorder: border(AppColors.forest, 1.8),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 1.8),
      ),
    );
  }
}

/// Campo que abre un selector (fecha, hora…) al tocarlo.
class PickerField extends StatelessWidget {
  const PickerField(
      {super.key, required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: scaled(context, 18), color: AppColors.forest),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

/// Mensaje de error en línea (formularios).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.dangerSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger)),
            ),
          ],
        ),
      ),
    );
  }
}


/// Selector de días de la semana: botones grandes, y «Todos los días» para
/// marcar todos de una vez.
class DaysPicker extends StatelessWidget {
  const DaysPicker({super.key, required this.selected, required this.onChanged});
  final Set<int> selected; // 1 = lunes … 7 = domingo
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChipTile(
          label: 'Todos los días',
          selected: selected.length == 7,
          onTap: () => onChanged({1, 2, 3, 4, 5, 6, 7}),
        ),
        for (var d = 1; d <= 7; d++)
          ChoiceChipTile(
            label: weekdayNames[d - 1],
            selected: selected.contains(d),
            onTap: () {
              final next = {...selected};
              if (!next.remove(d)) next.add(d);
              onChanged(next);
            },
          ),
      ],
    );
  }
}
