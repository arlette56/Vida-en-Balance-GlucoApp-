import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const bg = Color(0xFFFDFCF7);
  static const forest = Color(0xFF3B6B2A);
  static const forestDark = Color(0xFF263A1B);
  static const sage = Color(0xFF9DB27A);
  static const sageSoft = Color(0xFFEAF0DD);
  static const sageLine = Color(0xFFD3DBC1);
  static const ink = Color(0xFF2B2F26);
  static const muted = Color(0xFF6B7062);
  static const amber = Color(0xFFB8741A);
  static const amberSoft = Color(0xFFFBEFC9);
  static const danger = Color(0xFFC0392B);
  static const dangerSoft = Color(0xFFFBE9E7);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: GoogleFonts.loraTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    // Los botones tienen un alto MÍNIMO (no fijo): si el texto crece,
    // el botón crece con él y nada se corta.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    // Ventanas emergentes: casi a lo ancho de la pantalla para que el texto
    // tenga espacio aunque la letra sea grande.
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: GoogleFonts.lora(
          fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink),
      contentTextStyle: GoogleFonts.lora(fontSize: 16, color: AppColors.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bg,
      showDragHandle: true,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.forest
            : AppColors.sageLine,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// Escala un tamaño (ícono, caja) igual que el texto, para que todo crezca
/// parejo cuando se elige «Texto grande» o «Muy grande».
double scaled(BuildContext context, double size) =>
    MediaQuery.textScalerOf(context).scale(size);

/// `true` con letra «Grande» o «Muy grande»: las filas de 2–3 tarjetas se
/// acomodan una debajo de otra para que nada se apriete ni se corte.
bool usarLista(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.05;

/// Tipografía manuscrita usada en títulos de marca («Glucosa Registrada»).
TextStyle scriptStyle(double size, {Color color = AppColors.forest}) =>
    GoogleFonts.dancingScript(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color,
    );
