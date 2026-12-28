// nano_business_turn_resolver.dart
//
// QUÉ HACE:
// Helper especializado para resolución heurística de intenciones comerciales,
// coincidencia de productos en texto y transiciones del estado del carrito.
//
// CÓMO FUNCIONA:
// - Descompone el texto del cliente para identificar intenciones (precio, stock, políticas).
// - Realiza coincidencia determinista con el catálogo oficial de BusinessFacts.
// - Actualiza el carrito y la etapa del embudo comercial (CommercialConversationState).
//
// POR QUÉ EXISTE:
// Mantiene nano_business_runtime.dart limpio y estrictamente menor a 200 líneas (SOLID).

library;

import '../actions/commercial_structured_action.dart';
import '../business_facts.dart';
import '../business_product_matcher.dart';
import '../business_text_matcher.dart';
import '../state/commercial_cart_item.dart';
import '../state/commercial_conversation_state.dart';
import '../state/commercial_funnel_stage.dart';
import '../validation/business_validation_result.dart';

class NanoBusinessTurnResolver {
  const NanoBusinessTurnResolver();

  CommercialStructuredAction? resolveHeuristicAction(
    String text,
    BusinessFacts facts,
    CommercialConversationState state,
  ) {
    // Normaliza acentos y usa palabras completas: «ahora» no es «hora».
    final lower = normalizeText(text);
    bool has(String pattern) => RegExp('\\b(?:$pattern)\\b').hasMatch(lower);
    // 1. Solicitudes sensibles y traspaso a humano real (pagos, cierre, reclamos).
    if (has('comprobante|ya pague|transferi|consigne')) {
      return const PaymentClaimAction();
    }
    if (has('humano|asesor|persona|vendedor|dueno')) {
      return const EscalateToHumanAction(
        reason: 'Solicitud directa de atención humana',
      );
    }
    if (has(
      'cerrar negocio|cotizacion|cotizar|mayorista|al por mayor|'
      'descuento|rebaja|factura|contrato|empresa|convenio',
    )) {
      return const EscalateToHumanAction(
        reason: 'Cierre comercial o negociación — requiere asesor humano',
      );
    }
    if (has(
      'reclamo|queja|devolucion|reembolso|danado|roto|no llego|'
      'estafa|problema con mi pedido',
    )) {
      return const EscalateToHumanAction(
        reason: 'Reclamo o soporte postventa — requiere asesor humano',
      );
    }
    // 2. Intención directa de compra o reserva (genera borrador pendiente de confirmación).
    if (has(
      'quiero comprar|lo quiero|me lo llevo|quiero pedir|'
      'reservar|apartar|hacer pedido|confirmar pedido',
    )) {
      final matched = matchProductInText(lower, facts) ?? state.focusedProductId;
      if (matched != null && matched.isNotEmpty) {
        return AddToCartAction(
          productId: matched,
          quantity: _extractQuantity(lower),
        );
      }
    }
    // 3. Consultas de funcionamiento, beneficios, qué incluye y ficha técnica.
    if (has(
      'como funciona|para que sirve|que incluye|caracteristicas|'
      'detalles|beneficios|garantia|especificaciones|ficha|uso',
    )) {
      final matched = matchProductInText(lower, facts) ?? state.focusedProductId;
      if (matched != null && matched.isNotEmpty) {
        return PolicyQueryAction(policyTopic: 'product_info:$matched');
      }
    }
    if (has('precio|cuesta|vale')) {
      final matched = matchProductInText(lower, facts);
      return PriceQueryAction(
        productId: matched ?? state.focusedProductId ?? '',
      );
    }
    if (has('stock|disponible|disponibles|quedan')) {
      final matched = matchProductInText(lower, facts);
      return StockQueryAction(
        productId: matched ?? state.focusedProductId ?? '',
      );
    }
    if (has('horario|horarios|abren|hora')) {
      return const PolicyQueryAction(policyTopic: 'hours');
    }
    if (has('envio|envios|domicilio|entrega')) {
      return const PolicyQueryAction(policyTopic: 'delivery');
    }
    if (has('pago|pagos|tarjeta|transferencia')) {
      return const PolicyQueryAction(policyTopic: 'payments');
    }
    if (has('ubicacion|direccion')) {
      return const PolicyQueryAction(policyTopic: 'location');
    }
    if (has('catalogo|productos|venden')) {
      return const CatalogQueryAction();
    }
    // No inventa una intención de catálogo para cualquier mensaje.
    return null;
  }

  /// Reutiliza `matchesBusinessProduct` para detectar productos por nombre parcial,
  /// SKU, categoría, variantes o detalles sin exigir coincidencia literal exacta.
  String? matchProductInText(String text, BusinessFacts facts) {
    final normalized = normalizeText(text);
    final tokens = tokenizeText(normalized);
    for (final p in facts.products) {
      if (!p.isAvailable) continue;
      if (matchesBusinessProduct(normalized, tokens, p)) return p.id;
    }
    return null;
  }

  /// Extrae una cantidad entera razonable (1..50) si el cliente la indica en el mensaje.
  int _extractQuantity(String normalizedText) {
    final match = RegExp(r'\b([1-9]\d?)\b').firstMatch(normalizedText);
    final parsed = int.tryParse(match?.group(1) ?? '');
    if (parsed == null || parsed < 1 || parsed > 50) return 1;
    return parsed;
  }

  CommercialConversationState updateStateOnSuccess(
    CommercialConversationState state,
    CommercialStructuredAction action,
    AcceptedBusinessValidation val,
  ) {
    if (val.verifiedProduct != null) {
      final p = val.verifiedProduct!;
      if (action is AddToCartAction) {
        final currentCart = List<CommercialCartItem>.from(state.cart);
        final existingIdx = currentCart.indexWhere((i) => i.productId == p.id);
        if (existingIdx >= 0) {
          final prev = currentCart[existingIdx];
          currentCart[existingIdx] = CommercialCartItem(
            productId: prev.productId,
            productName: prev.productName,
            unitPrice: p.price.toDouble(),
            quantity: prev.quantity + action.quantity,
          );
        } else {
          currentCart.add(
            CommercialCartItem(
              productId: p.id,
              productName: p.name,
              unitPrice: p.price.toDouble(),
              quantity: action.quantity,
            ),
          );
        }
        return state.copyWith(
          stage: CommercialFunnelStage.cartActive,
          focusedProductId: p.id,
          cart: currentCart,
        );
      }
      return state.copyWith(
        stage: CommercialFunnelStage.interest,
        focusedProductId: p.id,
      );
    }
    return state;
  }
}
