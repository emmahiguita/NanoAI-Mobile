// nano_business_order_card.dart — Tarjeta interactiva de pedido con acciones en 1 toque.
//
// QUÉ HACE:
// Muestra referencia (`ORD-XXXX`), cliente, ítems, total, estado con color semántico y acciones
// rápidas para avanzar estado (`Confirmar pago` → `Enviado` → `Entregado`), copiar mensaje de
// cobro/estado para WhatsApp o eliminar el pedido.
//
// CÓMO FUNCIONA:
// Componente sin estado que delega mutaciones y copia al padre (`NanoBusinessOrdersTab`).
//
// POR QUÉ EXISTE:
// Mantiene `nano_business_orders_tab.dart` limpio y por debajo de 190 líneas (SRP).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../engine/business/checkout/commercial_order.dart';
import 'nano_business_order_actions.dart';

/// Tarjeta individual de un [CommercialOrder] en la pestaña Pedidos.
class NanoBusinessOrderCard extends StatelessWidget {
  const NanoBusinessOrderCard({
    super.key,
    required this.order,
    required this.onAdvanceStatus,
    required this.onCopyMessage,
    required this.onShareMessage,
    required this.onDelete,
  });

  final CommercialOrder order;
  final ValueChanged<OrderStatus> onAdvanceStatus;
  final VoidCallback onCopyMessage;
  final VoidCallback onShareMessage;
  final VoidCallback onDelete;

  static (Color, IconData) _statusStyle(OrderStatus s, ColorScheme cs) => switch (s) {
    OrderStatus.pendingPayment => (const Color(0xFFF59E0B), CupertinoIcons.time),
    OrderStatus.paid => (const Color(0xFF22C55E), CupertinoIcons.checkmark_seal_fill),
    OrderStatus.shipped => (const Color(0xFF38BDF8), CupertinoIcons.cube_box_fill),
    OrderStatus.delivered => (const Color(0xFF10B981), CupertinoIcons.check_mark_circled_solid),
    OrderStatus.cancelled => (cs.error, CupertinoIcons.xmark_circle_fill),
    OrderStatus.created => (cs.primary, CupertinoIcons.doc_text),
  };

  static (OrderStatus, String)? _nextAction(OrderStatus s) => switch (s) {
    OrderStatus.created || OrderStatus.pendingPayment => (OrderStatus.paid, 'Confirmar pago'),
    OrderStatus.paid => (OrderStatus.shipped, 'Marcar enviado'),
    OrderStatus.shipped => (OrderStatus.delivered, 'Entregado'),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (badgeColor, badgeIcon) = _statusStyle(order.status, cs);
    final next = _nextAction(order.status);
    final itemsLine = order.items.map((i) => '${i.quantity}x ${i.productName}').join(' · ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(badgeIcon, size: 17, color: badgeColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${order.orderReference}${order.customerName.isNotEmpty ? " · ${order.customerName}" : ""}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: cs.onSurface),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  order.status.label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: badgeColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(itemsLine, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          if (order.deliveryAddress != null && order.deliveryAddress!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('Entrega: ${order.deliveryAddress}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ],
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                '\$${formatCommercialMoney(order.totalAmount)}',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cs.onSurface),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Compartir cobro con cliente',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.share, size: 17, color: cs.primary),
                    onPressed: onShareMessage,
                  ),
                  IconButton(
                    tooltip: 'Copiar mensaje para cliente',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.doc_on_doc, size: 17, color: cs.primary),
                    onPressed: onCopyMessage,
                  ),
                  if (next != null) ...[
                    const SizedBox(width: 2),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => onAdvanceStatus(next.$1),
                      child: Text(
                        next.$2,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Eliminar pedido',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.delete, size: 16, color: cs.error),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
