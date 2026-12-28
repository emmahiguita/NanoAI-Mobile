// nano_business_customers_sheet.dart
//
// QUÉ HACE:
// Despliega la ventana flotante cristalina del directorio CRM de clientes del negocio,
// con buscador, etiquetas automáticas y acciones en 1 toque (recompra y cobro).
//
// CÓMO FUNCIONA:
// Escucha [CommercialOrderStore.revision], consulta [CommercialCustomerDirectory.buildProfiles]
// y delega cada fila visual a [NanoBusinessCustomerTile] dentro de [showNanoGlassWindow].
//
// POR QUÉ EXISTE:
// Cierra el ciclo de fidelización y cobranza sin añadir más pestañas a Nano Negocio (< 140L).

library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/commercial_customer_directory.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import 'nano_business_customer_tile.dart';
import 'nano_business_new_order_dialog.dart';
import 'nano_business_order_actions.dart';
import 'nano_business_sections.dart';

class NanoBusinessCustomersSheet extends ConsumerStatefulWidget {
  const NanoBusinessCustomersSheet({super.key});

  static Future<void> show(BuildContext context) async {
    await CommercialOrderStore.ensureLoaded();
    if (!context.mounted) return;
    await showNanoGlassWindow<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (_) => const NanoBusinessCustomersSheet(),
    );
  }

  @override
  ConsumerState<NanoBusinessCustomersSheet> createState() =>
      _CustomersSheetState();
}

class _CustomersSheetState extends ConsumerState<NanoBusinessCustomersSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final facts = ref.watch(businessFactsNotifierProvider);

    return ValueListenableBuilder<int>(
      valueListenable: CommercialOrderStore.revision,
      builder: (context, _, _) {
        final q = _query.trim().toLowerCase();
        final profiles = CommercialCustomerDirectory.buildProfiles()
            .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
            .toList(growable: false);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 36, bottom: 8),
                child: Text(
                  'Clientes y CRM (${profiles.length})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Buscar cliente…',
                  prefixIcon: const Icon(CupertinoIcons.search, size: 17),
                  isDense: true,
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(CupertinoIcons.clear_circled, size: 17),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              if (profiles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Tus clientes aparecerán automáticamente al registrar pedidos.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: profiles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = profiles[i];
                      return NanoBusinessCustomerTile(
                        profile: p,
                        onRemindPayment: p.latestPendingOrder == null
                            ? null
                            : () => shareOrderMessageAction(
                                  context,
                                  p.latestPendingOrder!,
                                  CommercialOrderStore.buildCustomerMessage(
                                    p.latestPendingOrder!,
                                    facts,
                                  ),
                                ),
                        onNewOrder: () async {
                          final created = await NanoBusinessNewOrderDialog.show(
                            context,
                            initialCustomerName: p.name,
                          );
                          if (created != null && context.mounted) {
                            showBusinessNotice(
                              context,
                              'Pedido ${created.orderReference} creado para ${p.name}.',
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
