import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/payments/nano_payment_destinations.dart';
import '../../engine/business/business_facts_providers.dart';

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

  /// Espera hidratacion y conserva medios existentes; no repite instrucciones iguales.
  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final notifier = ref.read(businessFactsNotifierProvider.notifier);
      await notifier.ready;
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
      final next = [if (current.isNotEmpty) current, ...additions].join('. ');
      final saved = additions.isEmpty || await notifier.setPayments(next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Medios de cobro guardados en el negocio.'
                  : 'No se guardaron los medios de cobro. Intentalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Activar la configuracion es distinto de efectuar o confirmar una transferencia.
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _saving ? null : _apply,
    icon: const Icon(Icons.add_card),
    label: Text(_saving ? 'Guardando...' : 'Usar estos medios en el negocio'),
  );
}
