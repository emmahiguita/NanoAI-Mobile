// business_order_draft_recorder.dart
//
// QUÉ HACE:
// Registra pedidos borrador en estado `pendingPayment` cuando un cliente manifiesta
// intención real de compra en WhatsApp o Telegram.
//
// CÓMO FUNCIONA:
// Verifica que exista un producto validado contra el catálogo, evita duplicar borradores
// recientes del mismo cliente y producto, y persiste el pedido en [CommercialOrderStore].
//
// POR QUÉ EXISTE:
// Automatiza la captura de pedidos sin jamás marcar un cobro como pagado automáticamente,
// dejando el cierre final y la verificación de pago en manos del comerciante (< 70 líneas).

library;

import '../actions/commercial_structured_action.dart';
import '../state/commercial_cart_item.dart';
import '../validation/business_validation_result.dart';
import 'commercial_order.dart';
import 'commercial_order_store.dart';

abstract final class BusinessOrderDraftRecorder {
  /// Registra un pedido borrador si la acción es un `AddToCartAction` validado.
  static Future<void> recordIfApplicable({
    required CommercialStructuredAction action,
    required AcceptedBusinessValidation validation,
    required String conversationId,
    required String channel,
    String? customerName,
  }) async {
    if (action is! AddToCartAction) return;
    final product = validation.verifiedProduct;
    if (product == null) return;

    await CommercialOrderStore.ensureLoaded();
    final now = DateTime.now();
    // Evita duplicar borradores si el cliente repite el mensaje dentro de 10 minutos.
    final alreadyExists = CommercialOrderStore.orders.any(
      (o) =>
          o.status == OrderStatus.pendingPayment &&
          o.conversationId == conversationId &&
          o.items.any((i) => i.productId == product.id) &&
          now.difference(o.createdAt).inMinutes < 10,
    );
    if (alreadyExists) return;

    final cleanName = (customerName ?? '').trim();
    final displayCustomer = cleanName.isNotEmpty
        ? cleanName
        : 'Cliente ($channel)';
    await CommercialOrderStore.createOrder(
      customerName: displayCustomer,
      conversationId: conversationId,
      deliveryAddress: 'Canal: $channel',
      items: [
        CommercialCartItem(
          productId: product.id,
          productName: product.name,
          unitPrice: product.price.toDouble(),
          quantity: action.quantity,
        ),
      ],
    );
  }
}
