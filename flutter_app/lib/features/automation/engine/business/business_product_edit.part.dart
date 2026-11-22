part of 'business_facts_providers.dart';

/// Conserva el contrato de edición de fichas sobre la cola de guardado.
mixin _BusinessProductEditing on _BusinessFactsState {
  /// Valida identidad y unicidad con el catálogo más reciente de la cola.
  Future<BusinessProductSaveResult> upsertProduct(
    BusinessProduct product, {
    bool editing = false,
  }) async {
    var rejected = BusinessProductSaveResult.unavailable;
    final saved = await _persist((current) {
      final name = normalizeText(product.name.trim());
      if (name.isEmpty ||
          product.id.trim().isEmpty ||
          product.price < 0 ||
          (product.stock ?? 0) < 0) {
        rejected = BusinessProductSaveResult.invalid;
        return null;
      }
      final index = current.products.indexWhere(
        (item) => item.id == product.id,
      );
      if (editing && index < 0) {
        rejected = BusinessProductSaveResult.missing;
        return null;
      }
      if (current.products.any(
        (item) =>
            item.id != product.id && normalizeText(item.name.trim()) == name,
      )) {
        rejected = BusinessProductSaveResult.duplicateName;
        return null;
      }
      final products = [...current.products];
      if (index < 0) {
        products.add(product);
      } else {
        products[index] = product;
      }
      return current.copyWith(products: List.unmodifiable(products));
    });
    return saved ? BusinessProductSaveResult.saved : rejected;
  }
}
