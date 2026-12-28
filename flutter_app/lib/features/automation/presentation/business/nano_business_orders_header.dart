// nano_business_orders_header.dart — Cabecera KPI, barra de acciones y filtros de Pedidos.
//
// QUÉ HACE:
// Renderiza las tarjetas KPI de caja (Cobrado hoy, Por cobrar, Mes actual), la barra de
// acciones (`Nuevo pedido`, `Clientes`, `CSV`) y los chips de filtro por estado en la
// pestaña Pedidos de Nano Negocios.
//
// CÓMO FUNCIONA:
// Usa `LayoutBuilder` + `MediaQuery.textScalerOf` para adaptar la distribución entre
// teléfono (CTA `Nuevo pedido` a ancho completo + botones secundarios equilibrados + KPIs 2+1)
// y pantalla ancha (fila horizontal), evitando que los textos se partan en vertical.
//
// POR QUÉ EXISTE:
// Garantiza legibilidad universal en cualquier ancho/escala de fuente y mantiene
// `nano_business_orders_tab.dart` estrictamente por debajo de 200 líneas (SRP).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../engine/business/checkout/commercial_order.dart';
import 'nano_business_kpi_tile.dart';
import 'nano_business_order_actions.dart';

class NanoBusinessOrdersHeader extends StatelessWidget {
  const NanoBusinessOrdersHeader({
    super.key,
    required this.todayPaid,
    required this.pendingCount,
    required this.pendingTotal,
    required this.monthPaid,
    required this.hasOrders,
    required this.selectedFilter,
    required this.onNewOrder,
    required this.onOpenCustomers,
    required this.onExportCsv,
    required this.onFilterChanged,
  });

  final double todayPaid;
  final int pendingCount;
  final double pendingTotal;
  final double monthPaid;
  final bool hasOrders;
  final OrderStatus? selectedFilter;
  final VoidCallback onNewOrder;
  final VoidCallback onOpenCustomers;
  final VoidCallback onExportCsv;
  final ValueChanged<OrderStatus?> onFilterChanged;

  static const _filters = <(OrderStatus?, String)>[
    (null, 'Todos'),
    (OrderStatus.pendingPayment, 'Por cobrar'),
    (OrderStatus.paid, 'Pagados'),
    (OrderStatus.shipped, 'Enviados'),
    (OrderStatus.delivered, 'Entregados'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    final kpiPaid = NanoBusinessKpiTile(
      icon: CupertinoIcons.money_dollar_circle,
      label: 'Cobrado hoy',
      value: '\$${formatCommercialMoney(todayPaid)}',
      color: const Color(0xFF22C55E),
    );
    final kpiPending = NanoBusinessKpiTile(
      icon: CupertinoIcons.clock,
      label: 'Por cobrar ($pendingCount)',
      value: '\$${formatCommercialMoney(pendingTotal)}',
      color: const Color(0xFFF59E0B),
    );
    final kpiMonth = NanoBusinessKpiTile(
      icon: CupertinoIcons.calendar,
      label: 'Mes actual',
      value: '\$${formatCommercialMoney(monthPaid)}',
      color: cs.primary,
    );

    Widget singleLine(String text) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );

    final primaryBtn = FilledButton.icon(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      onPressed: onNewOrder,
      icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
      label: singleLine('Nuevo pedido'),
    );
    final customersBtn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      ),
      onPressed: onOpenCustomers,
      icon: const Icon(CupertinoIcons.person_2, size: 16),
      label: singleLine('Clientes'),
    );
    final csvBtn = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      ),
      onPressed: hasOrders ? onExportCsv : null,
      icon: const Icon(CupertinoIcons.share, size: 16),
      label: singleLine('Exportar CSV'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 460 && textScale <= 1.15;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: kpiPaid),
                    const SizedBox(width: 8),
                    Expanded(child: kpiPending),
                    const SizedBox(width: 8),
                    Expanded(child: kpiMonth),
                  ],
                ),
              )
            else ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: kpiPaid),
                    const SizedBox(width: 8),
                    Expanded(child: kpiPending),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              kpiMonth,
            ],
            const SizedBox(height: 10),
            if (wide)
              Row(
                children: [
                  Expanded(flex: 2, child: primaryBtn),
                  const SizedBox(width: 8),
                  Expanded(child: customersBtn),
                  const SizedBox(width: 8),
                  Expanded(child: csvBtn),
                ],
              )
            else ...[
              SizedBox(width: double.infinity, child: primaryBtn),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: customersBtn),
                  const SizedBox(width: 8),
                  Expanded(child: csvBtn),
                ],
              ),
            ],
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (st, label) in _filters) ...[
                    FilterChip(
                      selected: selectedFilter == st,
                      label: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onFilterChanged(st),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
