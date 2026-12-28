// commercial_customer_directory.dart
//
// QUÉ HACE:
// Construye en tiempo real un directorio CRM de clientes a partir de los pedidos reales
// guardados en [CommercialOrderStore], sin duplicar bases de datos ni exigir doble carga.
//
// CÓMO FUNCIONA:
// Agrupa los [CommercialOrder] por nombre normalizado de cliente, calcula total pagado,
// saldo pendiente, número de pedidos, última compra y etiqueta comercial automática
// (`Por cobrar`, `VIP`, `Frecuente` o `Nuevo`).
//
// POR QUÉ EXISTE:
// Da a cualquier comercio visibilidad inmediata de sus mejores clientes y cuentas por
// cobrar para hacer seguimiento respetuoso y ventas recurrentes (< 95 líneas, SRP).

library;

import 'commercial_order.dart';
import 'commercial_order_store.dart';

enum CommercialCustomerTag { pendingPayment, vip, frequent, regular }

extension CommercialCustomerTagLabel on CommercialCustomerTag {
  String get label => switch (this) {
    CommercialCustomerTag.pendingPayment => 'Por cobrar',
    CommercialCustomerTag.vip => 'VIP',
    CommercialCustomerTag.frequent => 'Frecuente',
    CommercialCustomerTag.regular => 'Cliente',
  };
}

final class CommercialCustomerProfile {
  const CommercialCustomerProfile({
    required this.name,
    required this.orderCount,
    required this.totalPaid,
    required this.pendingAmount,
    required this.lastOrderAt,
    required this.tag,
    this.latestPendingOrder,
  });

  final String name;
  final int orderCount;
  final double totalPaid;
  final double pendingAmount;
  final DateTime lastOrderAt;
  final CommercialCustomerTag tag;
  final CommercialOrder? latestPendingOrder;
}

abstract final class CommercialCustomerDirectory {
  /// Agrupa los pedidos reales en perfiles de cliente ordenados por prioridad comercial.
  static List<CommercialCustomerProfile> buildProfiles([
    List<CommercialOrder>? source,
  ]) {
    final orders = source ?? CommercialOrderStore.orders;
    final grouped = <String, List<CommercialOrder>>{};
    for (final order in orders) {
      final rawName = order.customerName.trim();
      final display = rawName.isEmpty ? 'Cliente sin nombre' : rawName;
      final key = display.toLowerCase();
      grouped.putIfAbsent(key, () => []).add(order);
    }

    final profiles = <CommercialCustomerProfile>[];
    for (final entry in grouped.values) {
      entry.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      var totalPaid = 0.0;
      var pendingAmount = 0.0;
      CommercialOrder? pendingOrder;

      for (final o in entry) {
        if (o.status == OrderStatus.pendingPayment) {
          pendingAmount += o.totalAmount;
          pendingOrder ??= o;
        } else if (o.status == OrderStatus.paid ||
            o.status == OrderStatus.shipped ||
            o.status == OrderStatus.delivered) {
          totalPaid += o.totalAmount;
        }
      }

      final tag = pendingAmount > 0
          ? CommercialCustomerTag.pendingPayment
          : entry.length >= 3
          ? CommercialCustomerTag.vip
          : entry.length == 2
          ? CommercialCustomerTag.frequent
          : CommercialCustomerTag.regular;

      profiles.add(
        CommercialCustomerProfile(
          name: entry.first.customerName.trim().isEmpty
              ? 'Cliente sin nombre'
              : entry.first.customerName.trim(),
          orderCount: entry.length,
          totalPaid: totalPaid,
          pendingAmount: pendingAmount,
          lastOrderAt: entry.first.createdAt,
          tag: tag,
          latestPendingOrder: pendingOrder,
        ),
      );
    }

    // Prioriza cuentas por cobrar y luego mayor facturación pagada.
    profiles.sort((a, b) {
      final byPending = b.pendingAmount.compareTo(a.pendingAmount);
      if (byPending != 0) return byPending;
      return b.totalPaid.compareTo(a.totalPaid);
    });
    return profiles;
  }
}
