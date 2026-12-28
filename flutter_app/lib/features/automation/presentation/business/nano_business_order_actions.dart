// nano_business_order_actions.dart
//
// QUÉ HACE:
// Centraliza las acciones de compartir cobros, exportar CSV y confirmar la eliminación
// segura de pedidos en la pestaña Pedidos de Nano Negocios.
//
// CÓMO FUNCIONA:
// Usa `SharePlus` para enviar el resumen de cobro o el archivo CSV contable y muestra un
// diálogo de confirmación antes de borrar un registro en [CommercialOrderStore].
//
// POR QUÉ EXISTE:
// Previene borrados accidentales de ventas y mantiene `nano_business_orders_tab.dart`
// por debajo de 200 líneas (SRP).

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../engine/business/business_product.dart';
import '../../engine/business/checkout/commercial_order.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import '../../engine/business/state/commercial_cart_item.dart';
import 'nano_business_sections.dart';

Rect _shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : const Rect.fromLTWH(1, 1, 1, 1);
}

/// Exporta el historial de pedidos a CSV y abre la hoja nativa de compartir.
Future<void> exportOrdersCsvAction(BuildContext context) async {
  try {
    final file = await CommercialOrderStore.exportCsvFile();
    if (!context.mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Pedidos Nano Negocios (CSV)',
        sharePositionOrigin: _shareOrigin(context),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      showBusinessNotice(context, 'No se pudo exportar el CSV de pedidos.');
    }
  }
}

/// Comparte el mensaje de cobro o estado de un pedido directamente a WhatsApp u otras apps.
Future<void> shareOrderMessageAction(
  BuildContext context,
  CommercialOrder order,
  String message,
) async {
  await SharePlus.instance.share(
    ShareParams(
      text: message,
      subject: 'Pedido ${order.orderReference}',
      sharePositionOrigin: _shareOrigin(context),
    ),
  );
}

/// Formatea montos comerciales con separador de miles (ej. `6.500.000`).
String formatCommercialMoney(num amount) => amount
    .round()
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

/// Crea y persiste un pedido desde la selección del modal `Nuevo pedido`.
Future<CommercialOrder> createOrderFromSelection({
  required List<BusinessProduct> products,
  required Map<String, int> quantities,
  required String customerName,
  required String deliveryAddress,
}) {
  final items = [
    for (final p in products)
      if ((quantities[p.id] ?? 0) > 0)
        CommercialCartItem(
          productId: p.id,
          productName: p.name,
          unitPrice: p.price.toDouble(),
          quantity: quantities[p.id]!,
        ),
  ];
  return CommercialOrderStore.createOrder(
    customerName: customerName.trim().isEmpty ? 'Cliente' : customerName.trim(),
    items: items,
    deliveryAddress: deliveryAddress,
  );
}

/// Solicita confirmación explícita antes de eliminar una venta registrada.
Future<void> confirmDeleteOrderAction(
  BuildContext context,
  CommercialOrder order,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('¿Eliminar ${order.orderReference}?'),
      content: const Text(
        'Esta acción elimina el registro del pedido y actualiza tus métricas de caja.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  if (ok == true) {
    await CommercialOrderStore.deleteOrder(order.id);
    if (context.mounted) {
      showBusinessNotice(context, 'Pedido ${order.orderReference} eliminado.');
    }
  }
}
