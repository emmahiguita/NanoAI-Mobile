// nano_business_customer_tile.dart
//
// QUÉ HACE:
// Dibuja la tarjeta individual de un cliente en el directorio CRM con etiqueta
// automática (`Por cobrar`, `VIP`, `Frecuente`), total comprado y acciones en 1 toque.
//
// CÓMO FUNCIONA:
// Componente sin estado que recibe [CommercialCustomerProfile] y delega el recordatorio
// de cobro o la creación de un nuevo pedido al padre.
//
// POR QUÉ EXISTE:
// Mantiene `nano_business_customers_sheet.dart` limpio y estrictamente < 200 líneas (SRP).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../engine/business/checkout/commercial_customer_directory.dart';
import 'nano_business_order_actions.dart';

class NanoBusinessCustomerTile extends StatelessWidget {
  const NanoBusinessCustomerTile({
    super.key,
    required this.profile,
    required this.onNewOrder,
    this.onRemindPayment,
  });

  final CommercialCustomerProfile profile;
  final VoidCallback onNewOrder;
  final VoidCallback? onRemindPayment;

  Color _tagColor(ColorScheme cs) => switch (profile.tag) {
    CommercialCustomerTag.pendingPayment => const Color(0xFFF59E0B),
    CommercialCustomerTag.vip => const Color(0xFF22C55E),
    CommercialCustomerTag.frequent => cs.primary,
    CommercialCustomerTag.regular => cs.onSurfaceVariant,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final badgeColor = _tagColor(cs);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        profile.tag.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${profile.orderCount} pedido(s) · Pagado: \$${formatCommercialMoney(profile.totalPaid)}'
                  '${profile.pendingAmount > 0 ? " · Pendiente: \$${formatCommercialMoney(profile.pendingAmount)}" : ""}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (onRemindPayment != null)
            IconButton(
              tooltip: 'Recordar cobro',
              visualDensity: VisualDensity.compact,
              icon: const Icon(CupertinoIcons.share, size: 18, color: Color(0xFFF59E0B)),
              onPressed: onRemindPayment,
            ),
          IconButton(
            tooltip: 'Nuevo pedido para ${profile.name}',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.add_shopping_cart_rounded, size: 18, color: cs.primary),
            onPressed: onNewOrder,
          ),
        ],
      ),
    );
  }
}
