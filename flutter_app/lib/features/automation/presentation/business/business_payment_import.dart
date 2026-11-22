import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/payments/nano_payment_destinations.dart';
import '../../engine/business/business_facts_providers.dart';
import '../widgets/settings_row.dart';

/// Incorpora los medios confirmados a los hechos reales que lee el agente comercial.
class BusinessPaymentImport extends ConsumerStatefulWidget {
  const BusinessPaymentImport({super.key});

  /// La persistencia tiene un unico propietario durante la operacion.
  @override
  ConsumerState<BusinessPaymentImport> createState() =>
      _BusinessPaymentImportState();
}

class _BusinessPaymentImportState extends ConsumerState<BusinessPaymentImport> {
  bool _saving = false;

  /// Espera los datos actuales y presenta los destinos antes de guardarlos.
  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final notifier = ref.read(businessFactsNotifierProvider.notifier);
      await notifier.requireReady();
      if (!mounted) return;
      final current = ref.read(businessFactsNotifierProvider).payments.trim();
      final additions = <String>[];
      if (!current.contains(NanoPaymentDestinations.breBKey)) {
        additions.add('Bre-B (Nu): ${NanoPaymentDestinations.breBKey}');
      }
      final paypal = NanoPaymentDestinations.paypalPaymentUri;
      if (paypal != null && !current.contains(paypal.toString())) {
        additions.add('Enlace de pago (PayPal): $paypal');
      }
      if (additions.isEmpty) {
        _notice('Estos medios de cobro ya están configurados.');
        return;
      }
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Añadir medios de cobro'),
          content: SingleChildScrollView(child: Text(additions.join('\n\n'))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Añadir'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      final saved = await notifier.appendPayments(additions);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Medios de cobro guardados.'
                  : 'No se pudieron guardar los medios de cobro.',
            ),
          ),
        );
      }
    } catch (_) {
      _notice('No se pudieron cargar los medios de pago guardados.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Informa el resultado desde el contexto de la pestaña.
  void _notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// Activar la configuración es distinto de efectuar o confirmar una transferencia.
  @override
  Widget build(BuildContext context) => SettingsRow(
    onTap: _saving ? null : _apply,
    icon: CupertinoIcons.plus_rectangle_on_rectangle,
    title: _saving
        ? 'Preparando medios de cobro…'
        : 'Añadir destinos de cobro',
    subtitle: 'Revisa los destinos de Bre-B y PayPal configurados en Nano.',
  );
}
