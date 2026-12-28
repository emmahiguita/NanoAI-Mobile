// nano_business_payments_tab.dart — Pestaña Pagos de Nano Negocios.
//
// QUÉ HACE:
// Presenta los métodos de cobro elegidos libremente por el negocio con resumen visual
// de medios activos (transferencia, billetera, enlace, efectivo, QR) y editor guiado/libre.
//
// CÓMO FUNCIONA:
// Lee `payments` desde `businessFactsNotifierProvider`, detecta los métodos activos con
// `PaymentMethodsData.fromText` y abre `PaymentMethodsDialog` para editar sin imponer pasarelas.
//
// POR QUÉ EXISTE:
// Da claridad inmediata al comerciante sobre qué métodos informa su vendedor IA (< 110L, SRP).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../widgets/dialogs/payment_methods_dialog.dart';
import '../widgets/dialogs/payment_methods_models.dart';
import '../widgets/settings_row.dart';
import 'nano_business_sections.dart';

/// Sección integrada de medios de cobro dentro de la pestaña Negocio.
class NanoBusinessPaymentsSection extends ConsumerWidget {
  const NanoBusinessPaymentsSection({super.key});

  List<String> _activeBadges(String raw) {
    final parsed = PaymentMethodsData.fromText(raw);
    return [
      if (parsed.hasTransfer) 'Transferencia',
      if (parsed.hasWallet) 'Billetera digital',
      if (parsed.hasLink) 'Enlace de pago',
      if (parsed.hasCod) 'Efectivo / Contra entrega',
      if (parsed.hasQr) 'Código QR',
      if (parsed.requireHumanVerify) 'Pide comprobante',
    ];
  }

  /// Lee los medios actuales desde el mismo registro que usa el agente con iconografía limpia.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(
      businessFactsNotifierProvider.select((facts) => facts.payments),
    );
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    final badges = payments.trim().isEmpty ? const <String>[] : _activeBadges(payments);
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoBusinessSection(
          'Medios de pago',
          children: [
            SettingsRow(
              icon: CupertinoIcons.creditcard,
              title: 'Métodos e instrucciones de cobro',
              subtitle: payments.trim().isEmpty
                  ? 'Elige los medios que acepta tu negocio (transferencia, tarjeta, billetera o efectivo).'
                  : payments.trim(),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => PaymentMethodsDialog(initial: payments),
                save: notifier.setPayments,
              ),
            ),
            if (badges.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final label in badges)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text(
            'Cada empresa elige sus medios de cobro y envío; Nano solo comunica tus instrucciones al cliente.',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
