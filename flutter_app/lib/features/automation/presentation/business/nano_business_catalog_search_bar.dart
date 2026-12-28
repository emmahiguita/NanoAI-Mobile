// nano_business_catalog_search_bar.dart
//
// QUÉ HACE:
// Barra de búsqueda instantánea (nombre, SKU, categoría) y chips de filtro de stock
// para la pestaña Catálogo de Nano Negocios.
//
// CÓMO FUNCIONA:
// Emite cambios de consulta y filtro al padre sin mantener estado de negocio propio.
//
// POR QUÉ EXISTE:
// Permite encontrar productos en 1 segundo en catálogos grandes y mantiene
// `nano_business_catalog_tab.dart` estrictamente por debajo de 200 líneas (SRP).

import 'package:flutter/material.dart';

import '../../../../core/widgets/nano_search_field.dart';
import '../../engine/business/business_facts.dart';

enum CatalogStockFilter { all, available, outOfStock }

/// Filtra la lista de productos por texto (nombre, SKU, categoría) y estado de stock.
List<BusinessProduct> filterBusinessCatalogProducts(
  List<BusinessProduct> all,
  String query,
  CatalogStockFilter filter,
) {
  final q = query.trim().toLowerCase();
  return all.where((p) {
    final matchesStock = switch (filter) {
      CatalogStockFilter.all => true,
      CatalogStockFilter.available =>
        p.isAvailable && (p.stock == null || p.stock! > 0),
      CatalogStockFilter.outOfStock => !p.isAvailable || p.stock == 0,
    };
    if (!matchesStock) return false;
    if (q.isEmpty) return true;
    return p.name.toLowerCase().contains(q) ||
        (p.sku ?? '').toLowerCase().contains(q) ||
        (p.category ?? '').toLowerCase().contains(q);
  }).toList(growable: false);
}

class NanoBusinessCatalogSearchBar extends StatelessWidget {
  const NanoBusinessCatalogSearchBar({
    super.key,
    required this.controller,
    required this.query,
    required this.filter,
    required this.onQueryChanged,
    required this.onFilterChanged,
  });

  final TextEditingController controller;
  final String query;
  final CatalogStockFilter filter;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<CatalogStockFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NanoSearchField(
            controller: controller,
            hint: 'Buscar por nombre, SKU o categoría…',
            compact: true,
            onChanged: onQueryChanged,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final (f, label) in const [
                (CatalogStockFilter.all, 'Todos'),
                (CatalogStockFilter.available, 'Disponibles'),
                (CatalogStockFilter.outOfStock, 'Agotados / pausados'),
              ])
                FilterChip(
                  selected: filter == f,
                  label: Text(label, style: const TextStyle(fontSize: 11.5)),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => onFilterChanged(f),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
