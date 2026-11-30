import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../routes.dart';
import '../state.dart';
import '../theme.dart';

/// Botón grande para llamar al familiar del cliente con un solo toque.
/// Abre el marcador del teléfono con el número ya escrito.
class EmergencyButton extends StatelessWidget {
  const EmergencyButton({super.key});

  Future<void> _call(BuildContext context, String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el teléfono')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = AppScope.of(context).user!.telefonoEmergencia.trim();

    // Sin teléfono guardado: invita a agregarlo.
    if (phone.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.pushNamed(context, Routes.perfil),
          icon: const Icon(Icons.phone_outlined),
          label: const Text('Agregar teléfono de emergencia'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FilledButton.icon(
        onPressed: () => _call(context, phone),
        icon: const Icon(Icons.phone_in_talk, size: 28),
        label: const Text(
          'Llamar a mi familiar',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(64),
          backgroundColor: AppColors.danger,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}
