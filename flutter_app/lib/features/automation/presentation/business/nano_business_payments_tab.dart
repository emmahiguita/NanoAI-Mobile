import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../widgets/dialogs/payment_methods_dialog.dart';
import '../widgets/settings_row.dart';
import 'business_payment_import.dart';
import 'nano_business_sections.dart';

/// Gestiona las instrucciones de pago que el agente puede comunicar al cliente.
class NanoBusinessPaymentsTab extends ConsumerWidget {
  const NanoBusinessPaymentsTab({super.key});

  /// Lee los medios actuales desde el mismo registro que usa el agente con iconografía limpia.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(
      businessFactsNotifierProvider.select((facts) => facts.payments),
    );
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    return NanoBusinessList(
      children: [
        NanoBusinessSection(
          'Medios de pago',
          children: [
            SettingsRow(
              icon: CupertinoIcons.creditcard,
              title: 'Métodos e instrucciones de cobro',
              subtitle: payments.trim().isEmpty
                  ? 'Indica los medios que aceptas y cómo pagar.'
                  : payments.trim(),
              onTap: () => editBusinessValue<String>(
                context,
                editor: (_) => PaymentMethodsDialog(initial: payments),
                save: notifier.setPayments,
              ),
            ),
            const BusinessPaymentImport(),
          ],
        ),
      ],
    );
  }
}
