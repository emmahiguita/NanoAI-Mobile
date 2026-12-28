// nano_business_orders_tab.dart — Pestaña de Pedidos y Caja diaria de Nano Negocios.
//
// QUÉ HACE:
// Muestra métricas reales de caja (Cobrado hoy, Por cobrar, Este mes), filtros por estado,
// creación de pedidos desde el catálogo, cambio de estado en 1 toque, copia de mensaje de
// cobro para WhatsApp y exportación contable en CSV.
//
// CÓMO FUNCIONA:
// Escucha [CommercialOrderStore.revision] y `businessFactsNotifierProvider`, delegando tarjetas
// a [NanoBusinessOrderCard] y creación a [NanoBusinessNewOrderDialog].
//
// POR QUÉ EXISTE:
// Convierte Nano Negocios en un punto operativo completo de ventas y cobros (< 175L, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/commercial_order.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import 'nano_business_customers_sheet.dart';
import 'nano_business_new_order_dialog.dart';
import 'nano_business_order_actions.dart';
import 'nano_business_order_card.dart';
import 'nano_business_orders_header.dart';
import 'nano_business_sections.dart';

/// Pestaña operativa de pedidos, caja del día y exportación contable CSV.
class NanoBusinessOrdersTab extends ConsumerStatefulWidget {
  const NanoBusinessOrdersTab({super.key});

  @override
  ConsumerState<NanoBusinessOrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends ConsumerState<NanoBusinessOrdersTab> {
  OrderStatus? _filter;

  @override
  void initState() {
    super.initState();
    CommercialOrderStore.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final facts = ref.watch(businessFactsNotifierProvider);

    return ValueListenableBuilder<int>(
      valueListenable: CommercialOrderStore.revision,
      builder: (context, _, _) {
        final summary = CommercialOrderStore.summary();
        final all = CommercialOrderStore.orders;
        final visible = _filter == null
            ? all
            : all
                  .where(
                    (o) => _filter == OrderStatus.pendingPayment
                        ? (o.status == OrderStatus.pendingPayment ||
                              o.status == OrderStatus.created)
                        : o.status == _filter,
                  )
                  .toList(growable: false);

        return NanoBusinessList(
          children: [
            const SizedBox(height: 6),
            NanoBusinessOrdersHeader(
              todayPaid: summary.todayPaid,
              pendingCount: summary.pendingCount,
              pendingTotal: summary.pendingTotal,
              monthPaid: summary.monthPaid,
              hasOrders: all.isNotEmpty,
              selectedFilter: _filter,
              onNewOrder: () async {
                final created = await NanoBusinessNewOrderDialog.show(context);
                if (created != null && context.mounted) {
                  showBusinessNotice(
                    context,
                    'Pedido ${created.orderReference} creado (\$${formatCommercialMoney(created.totalAmount)}).',
                  );
                }
              },
              onOpenCustomers: () => NanoBusinessCustomersSheet.show(context),
              onExportCsv: () => exportOrdersCsvAction(context),
              onFilterChanged: (st) => setState(() => _filter = st),
            ),
            const SizedBox(height: 10),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    all.isEmpty
                        ? 'Aún no hay pedidos registrados. Pulsa "Nuevo pedido" para crear el primero.'
                        : 'No hay pedidos en este estado.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                ),
              )
            else
              for (final o in visible) ...[
                NanoBusinessOrderCard(
                  order: o,
                  onAdvanceStatus: (next) async {
                    HapticFeedback.selectionClick();
                    final wasPending = o.status != OrderStatus.paid;
                    await CommercialOrderStore.updateStatus(o.id, next);
                    if (wasPending && next == OrderStatus.paid) {
                      final sold = <String, int>{};
                      for (final item in o.items) {
                        sold[item.productId] =
                            (sold[item.productId] ?? 0) + item.quantity;
                      }
                      await ref
                          .read(businessFactsNotifierProvider.notifier)
                          .decrementStockForItems(sold);
                    }
                    if (context.mounted) {
                      showBusinessNotice(
                        context,
                        next == OrderStatus.paid
                            ? '${o.orderReference} → Pagado · stock actualizado'
                            : '${o.orderReference} → ${next.label}',
                      );
                    }
                  },
                  onCopyMessage: () async {
                    final msg = CommercialOrderStore.buildCustomerMessage(o, facts);
                    await Clipboard.setData(ClipboardData(text: msg));
                    if (context.mounted) showBusinessNotice(context, 'Mensaje de ${o.orderReference} copiado');
                  },
                  onShareMessage: () => shareOrderMessageAction(
                    context,
                    o,
                    CommercialOrderStore.buildCustomerMessage(o, facts),
                  ),
                  onDelete: () => confirmDeleteOrderAction(context, o),
                ),
                const SizedBox(height: 8),
              ],
          ],
        );
      },
    );
  }
}
