import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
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

  /// Da ancho completo a la búsqueda cuando la ventana o el texto lo requieren.
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      NanoSpacing.lg, NanoSpacing.xs, NanoSpacing.lg, NanoSpacing.sm,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final narrow = showCatalogControls &&
            constraints.maxWidth < 220 + MediaQuery.textScalerOf(context).scale(13) * 4;
        return Flex(
          direction: narrow ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: narrow
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          children: [
            Flexible(
              flex: narrow ? 0 : 1,
              child: BusinessLibrarySearchBar(
                query: query,
                isDark: theme.brightness == Brightness.dark,
                onQuery: onQueryChanged,
                padding: EdgeInsets.zero,
                placeholder: 'Buscar productos o SKU',
              ),
            ),
            if (showCatalogControls) ...[
              const SizedBox(width: NanoSpacing.xs, height: NanoSpacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Builder(
                    builder: (buttonContext) => IconButton(
                      tooltip: 'Ordenar · ${_labels[sortBy] ?? 'Nombre'}',
                      onPressed: () => _sort(buttonContext),
                      color: sortBy == 'name' ? colors.onSurfaceVariant : colors.primary,
                      icon: const Icon(Icons.sort_rounded),
                    ),
                  ),
                  IconButton(
                    tooltip: isGridView ? 'Ver lista' : 'Ver cuadrícula',
                    onPressed: onToggleView,
                    color: colors.onSurfaceVariant,
                    icon: Icon(isGridView ? Icons.view_list_outlined : Icons.grid_view_outlined),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    ),
  );
}
