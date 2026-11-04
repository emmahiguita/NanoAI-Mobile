part of 'business_store_content.dart';

/// Busca y ordena copias de los datos reales sin modificar el inventario.
extension _StoreQueries on _BusinessStoreContentState {
  /// Usa la misma etiqueta para filtrar y para buscar fichas sin categoría.
  String _category(BusinessProduct product) {
    final category = product.category?.trim() ?? '';
    return category.isEmpty ? 'Sin categoría' : category;
  }

  /// Colapsa variantes de escritura y conserva un nombre legible por categoría.
  List<String> get _categories {
    final labels = <String, String>{};
    for (final product in widget.products) {
      final label = _category(product);
      final key = storeSearchKey(label);
      labels.putIfAbsent(key, () => label);
    }
    final keys = labels.keys.toList()..sort();
    return [for (final key in keys) labels[key]!];
  }

  /// Incluye SKU, variantes y descripción y usa el nombre para desempatar.
  List<BusinessProduct> _filteredProducts(String category) {
    final categoryKey = storeSearchKey(category);
    final products = widget.products.where((product) {
      final label = _category(product);
      return (categoryKey.isEmpty || storeSearchKey(label) == categoryKey) &&
          storeMatches(_query, [
            product.name,
            product.details,
            product.sku ?? '',
            label,
            ...product.variants,
          ]);
    }).toList();
    return products..sort((a, b) {
      final order = switch (_sortBy) {
        'price_asc' => a.price.compareTo(b.price),
        'price_desc' => b.price.compareTo(a.price),
        'stock' => (b.stock ?? -1).compareTo(a.stock ?? -1),
        _ => 0,
      };
      if (order != 0) return order;
      final nameOrder = storeSearchKey(
        a.name,
      ).compareTo(storeSearchKey(b.name));
      return nameOrder == 0 ? a.id.compareTo(b.id) : nameOrder;
    });
  }
}
