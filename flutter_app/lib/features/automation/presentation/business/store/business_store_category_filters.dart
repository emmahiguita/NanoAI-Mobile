import 'package:flutter/material.dart';

/// Filtros desplazables que pueden crecer con la escala de texto del sistema.
class BusinessStoreCategoryFilters extends StatelessWidget {
  const BusinessStoreCategoryFilters({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;

  /// Mantiene todos los filtros accesibles en ventanas estrechas.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
    child: Row(
      children: [
        for (final category in ['', ...categories])
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilterChip(
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              label: Text(category.isEmpty ? 'Todos' : category),
              selected: selectedCategory == category,
              onSelected: (_) => onCategorySelected(category),
            ),
          ),
      ],
    ),
  );
}
