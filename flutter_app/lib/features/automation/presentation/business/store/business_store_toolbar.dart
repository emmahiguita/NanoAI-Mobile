import 'package:flutter/material.dart';
import '../business_library_action_menu.dart';
import '../business_library_search_bar.dart';

/// Búsqueda común y controles de orden y vista exclusivos del catálogo real.
class BusinessStoreToolbar extends StatelessWidget {
  const BusinessStoreToolbar({
    super.key,
    required this.query,
    required this.sortBy,
    required this.isGridView,
    required this.showCatalogControls,
    required this.onQueryChanged,
    required this.onSortChanged,
    required this.onToggleView,
  });

  final String query, sortBy;
  final bool isGridView, showCatalogControls;
  final ValueChanged<String> onQueryChanged, onSortChanged;
  final VoidCallback onToggleView;

  static const _labels = {
    'name': 'Nombre',
    'price_asc': 'Menor precio',
    'price_desc': 'Mayor precio',
    'stock': 'Mayor stock',
  };

  /// Usa el selector compartido y respeta cancelación y desmontaje.
  Future<void> _sort(BuildContext context) async {
    final value = await showBusinessLibraryMenu(
      context,
      title: 'Ordenar catálogo',
      selectedValue: sortBy,
      options: [
        for (final item in _labels.entries)
          BusinessLibraryOption(item.key, item.value),
      ],
    );
    if (context.mounted && value != null && value != sortBy) {
      onSortChanged(value);
    }
  }

  /// Mantiene los controles compactos junto a una búsqueda flexible.
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
    child: Row(
      children: [
        Expanded(
          child: BusinessLibrarySearchBar(
            query: query,
            isDark: Theme.of(context).brightness == Brightness.dark,
            onQuery: onQueryChanged,
            padding: EdgeInsets.zero,
            placeholder: 'Buscar fichas',
          ),
        ),
        if (showCatalogControls) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Ordenar: ${_labels[sortBy] ?? 'Nombre'}',
            onPressed: () => _sort(context),
            iconSize: 19,
            icon: const Icon(Icons.sort_rounded),
          ),
          IconButton(
            tooltip: isGridView ? 'Ver lista' : 'Ver cuadrícula',
            onPressed: onToggleView,
            iconSize: 19,
            icon: Icon(
              isGridView ? Icons.view_list_outlined : Icons.grid_view_outlined,
            ),
          ),
        ],
      ],
    ),
  );
}
