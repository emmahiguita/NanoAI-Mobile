// commercial_order.dart — Entidad inmutable de Pedido Comercial en Nano Negocio.
//
// QUÉ HACE:
// Modela cada pedido con ID, referencia única (`ORD-XXXX`), cliente, ítems del catálogo,
// total, dirección, guía de envío opcional, estado del ciclo comercial y fecha.
//
// CÓMO FUNCIONA:
// Provee serialización JSON segura, `copyWith` inmutable y etiquetas legibles en español
// para la pestaña de Pedidos y exportación contable CSV.
//
// POR QUÉ EXISTE:
// Separa la entidad de dominio Pedido del almacenamiento y del transporte (< 120 líneas, SRP).
library;

import '../state/commercial_cart_item.dart';

enum OrderStatus {
  created,
  pendingPayment,
  paid,
  shipped,
  delivered,
  cancelled;

  String get label => switch (this) {
    OrderStatus.created => 'Creado',
    OrderStatus.pendingPayment => 'Por cobrar',
    OrderStatus.paid => 'Pagado',
    OrderStatus.shipped => 'Enviado',
    OrderStatus.delivered => 'Entregado',
    OrderStatus.cancelled => 'Cancelado',
  };
}

final class CommercialOrder {
  final String id;
  final String orderReference;
  final String conversationId;
  final String customerName;
  final List<CommercialCartItem> items;
  final double totalAmount;
  final String? deliveryAddress;
  final String? trackingCode;
  final OrderStatus status;
  final DateTime createdAt;

  const CommercialOrder({
    required this.id,
    required this.orderReference,
    required this.conversationId,
    this.customerName = '',
    required this.items,
    required this.totalAmount,
    this.deliveryAddress,
    this.trackingCode,
    this.status = OrderStatus.created,
    required this.createdAt,
  });

  CommercialOrder copyWith({
    String? customerName,
    String? deliveryAddress,
    String? trackingCode,
    OrderStatus? status,
  }) => CommercialOrder(
    id: id,
    orderReference: orderReference,
    conversationId: conversationId,
    customerName: customerName ?? this.customerName,
    items: items,
    totalAmount: totalAmount,
    deliveryAddress: deliveryAddress ?? this.deliveryAddress,
    trackingCode: trackingCode ?? this.trackingCode,
    status: status ?? this.status,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderReference': orderReference,
    'conversationId': conversationId,
    if (customerName.isNotEmpty) 'customerName': customerName,
    'items': [for (final i in items) i.toJson()],
    'totalAmount': totalAmount,
    if (deliveryAddress != null) 'deliveryAddress': deliveryAddress,
    if (trackingCode != null && trackingCode!.isNotEmpty) 'trackingCode': trackingCode,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CommercialOrder.fromJson(Map<String, dynamic> json) => CommercialOrder(
    id: (json['id'] as String?) ?? '',
    orderReference: (json['orderReference'] as String?) ?? '',
    conversationId: (json['conversationId'] as String?) ?? '',
    customerName: (json['customerName'] as String?) ?? '',
    items: [
      for (final i in (json['items'] as List?) ?? const [])
        if (i is Map) CommercialCartItem.fromJson(i.cast<String, dynamic>()),
    ],
    totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
    deliveryAddress: json['deliveryAddress'] as String?,
    trackingCode: json['trackingCode'] as String?,
    status: _parseStatus(json['status'] as String?),
    createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
  );

  static OrderStatus _parseStatus(String? name) =>
      OrderStatus.values.where((s) => s.name == name).firstOrNull ?? OrderStatus.created;
}
