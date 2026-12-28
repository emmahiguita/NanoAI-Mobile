// nano_business_new_order_dialog.dart — Modal rápido para crear pedidos desde el catálogo real.
//
// QUÉ HACE:
// Permite al comerciante seleccionar productos reales de `businessFactsNotifierProvider`, ajustar
// cantidades (`-/+`), ingresar nombre del cliente y dirección opcional, y crear un
// [CommercialOrder] listo para cobrar y compartir por WhatsApp.
//
// CÓMO FUNCIONA:
// Calcula el total en tiempo real y guarda el pedido en [CommercialOrderStore.createOrder].
//
// POR QUÉ EXISTE:
// Cierra el flujo catálogo → pedido real sin inflar `nano_business_orders_tab.dart` (< 170L, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/commercial_order.dart';
import 'nano_business_order_actions.dart';

/// Modal para registrar un pedido real usando el catálogo del negocio.
class NanoBusinessNewOrderDialog extends ConsumerStatefulWidget {
  const NanoBusinessNewOrderDialog({super.key, this.initialProductId, this.initialCustomerName});

  final String? initialProductId, initialCustomerName;

  static Future<CommercialOrder?> show(
    BuildContext context, {
    String? initialProductId,
    String? initialCustomerName,
  }) => showNanoGlassWindow<CommercialOrder>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 460),
    builder: (_) => NanoBusinessNewOrderDialog(initialProductId: initialProductId, initialCustomerName: initialCustomerName),
  );

  @override
  ConsumerState<NanoBusinessNewOrderDialog> createState() => _NewOrderState();
}

class _NewOrderState extends ConsumerState<NanoBusinessNewOrderDialog> {
  final _customerCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final Map<String, int> _qty = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialProductId;
    if (initial != null && initial.isNotEmpty) _qty[initial] = 1;
    final customer = widget.initialCustomerName?.trim();
    if (customer != null && customer.isNotEmpty) _customerCtrl.text = customer;
  }

  @override
  void dispose() {
    _customerCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final products = ref.watch(businessFactsNotifierProvider).products
        .where((p) => p.isAvailable && (p.treatsAsService || p.stock == null || p.stock! > 0))
        .toList()
      ..sort((a, b) => (_qty[b.id] ?? 0).compareTo(_qty[a.id] ?? 0));
    final insets = MediaQuery.of(context).viewInsets;
    var total = 0.0;
    for (final p in products) {
      total += p.price * (_qty[p.id] ?? 0);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, insets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(right: 36, bottom: 10),
              child: Text('Nuevo pedido', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            TextField(
              controller: _customerCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Cliente (nombre o teléfono)',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _addressCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Dirección o entrega (opcional)',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            if (products.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Agrega primero al menos un producto disponible en la pestaña Catálogo.',
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 230),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final p = products[i];
                    final count = _qty[p.id] ?? 0;
                    final maxStock = (!p.treatsAsService && p.stock != null) ? p.stock! : null;
                    final sub = maxStock != null
                        ? '\$${formatCommercialMoney(p.price)} · Stock: $maxStock'
                        : '\$${formatCommercialMoney(p.price)}';
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: count > 0 ? cs.primaryContainer.withValues(alpha: 0.35) : cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline_rounded, size: 19), onPressed: count > 0 ? () => setState(() => _qty[p.id] = count - 1) : null),
                          Text('$count', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline_rounded, size: 19), onPressed: (maxStock == null || count < maxStock) ? () => setState(() => _qty[p.id] = count + 1) : null),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('Total: \$${formatCommercialMoney(total)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _saving || total <= 0
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          final order = await createOrderFromSelection(
                            products: products,
                            quantities: _qty,
                            customerName: _customerCtrl.text,
                            deliveryAddress: _addressCtrl.text,
                          );
                          if (context.mounted) Navigator.of(context).pop(order);
                        },
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text('Crear pedido'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
