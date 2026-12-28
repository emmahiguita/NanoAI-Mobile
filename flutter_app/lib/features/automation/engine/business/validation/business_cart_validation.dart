// business_cart_validation.dart
//
// QUÉ HACE:
// Valida propuestas de carrito y consultas detalladas sobre el funcionamiento de productos.
//
// CÓMO FUNCIONA:
// Verifica existencia, stock y ficha descriptiva (`details`, `variants`, precio) en [BusinessFacts].
//
// POR QUÉ EXISTE:
// Mantiene `business_response_validator.dart` por debajo de 200 líneas sin inventar datos (SRP).

part of 'business_response_validator.dart';

extension _BusinessCartValidation on BusinessResponseValidator {
  /// Explica cómo funciona un producto usando únicamente su ficha real registrada.
  BusinessValidationResult _validateProductInfo(String productId) {
    final product = _findProduct(productId);
    if (product == null) {
      return const RejectedBusinessValidation(
        reason: 'Producto no encontrado para ficha',
        fallbackReply:
            'No encontré ese producto en el catálogo. ¿Cuál te gustaría consultar?',
      );
    }
    final parts = <String>['${product.name} (${product.priceLabel})'];
    if (product.details.trim().isNotEmpty) {
      parts.add(product.details.trim());
    }
    if (product.variants.isNotEmpty) {
      parts.add('Opciones disponibles: ${product.variants.join(', ')}');
    }
    final stock = product.stock;
    if (stock != null) {
      parts.add(stock > 0 ? 'Disponible ($stock uds).' : 'Actualmente agotado.');
    }
    return AcceptedBusinessValidation(
      formattedReply: parts.join(' · '),
      verifiedProduct: product,
      suggestions: const ['Quiero comprar', 'Métodos de pago', 'Hablar con asesor'],
    );
  }

  BusinessValidationResult _validateAddToCart(AddToCartAction a) {
    final product = _findProduct(a.productId);
    if (product == null) {
      return RejectedBusinessValidation(
        reason: 'Producto no existe para orden: ${a.productId}',
        fallbackReply:
            'No pude agregar el producto porque no se encuentra registrado.',
      );
    }

    // Rechaza cantidades inválidas y stock desconocido antes de proponer el carrito.
    final availableStock = product.stock;
    if (a.quantity <= 0 || availableStock == null) {
      return const RejectedBusinessValidation(
        reason: 'Cantidad inválida o inventario sin registrar',
        fallbackReply:
            'Necesitamos confirmar cantidad y disponibilidad antes de añadir el producto.',
      );
    }
    if (availableStock < a.quantity) {
      return RejectedBusinessValidation(
        reason:
            'Stock insuficiente (solicitado: ${a.quantity}, disponible: $availableStock)',
        fallbackReply:
            'Solo nos quedan $availableStock unidades de ${product.name}. ¿Deseas llevar esa cantidad?',
      );
    }

    final total = product.price * a.quantity;
    final reply =
        'Pedido registrado como pendiente de confirmación: ${a.quantity}x ${product.name} '
        '(Total: \$$total). Un asesor o tú puedes confirmar el pago para cerrarlo.';

    return AcceptedBusinessValidation(
      formattedReply: reply,
      verifiedProduct: product,
      suggestions: const ['Ver métodos de pago', 'Hablar con asesor', 'Seguir viendo'],
    );
  }
}
