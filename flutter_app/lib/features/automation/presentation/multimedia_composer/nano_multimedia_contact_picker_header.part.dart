part of 'nano_multimedia_contact_picker_sheet.dart';

/// Encabezado estilo iOS para el menú desplegable MenuAnchor [RecipientPickerMenu].
///
/// QUÉ HACE:
/// - Muestra el título 'Destinatarios', badge con conteo y botón de acción 'Listo'.
/// - Ensambla el buscador compacto y las acciones de selección en lote.
///
/// POR QUÉ:
/// - Diseñado para MenuAnchor sin manijas de arrastre de sábana inferior (< 120 líneas).
class _RecipientPickerHeader extends StatelessWidget {
  const _RecipientPickerHeader({
    required this.searchController,
    required this.filter,
    required this.selectedCount,
    required this.totalFiltered,
    required this.allSelected,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.onSelectAll,
    required this.onClearSelection,
    required this.onDone,
    required this.accentColor,
    required this.isDark,
  });

  final TextEditingController searchController;
  final String filter;
  final int selectedCount;
  final int totalFiltered;
  final bool allSelected;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final VoidCallback onSelectAll;
  final VoidCallback onClearSelection;
  final VoidCallback onDone;
  final Color accentColor;
  final bool isDark;

  /// Encabezado de menu sin marco propio ni titulo que desplace la accion de cierre.
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 12, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                selectedCount == 0
                    ? 'Destinatarios'
                    : 'Destinatarios ($selectedCount)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton(onPressed: onDone, child: const Text('Listo')),
          ],
        ),
      ),
      _RecipientPickerSearchBar(
        searchController: searchController,
        filter: filter,
        onFilterChanged: onFilterChanged,
        onClearFilter: onClearFilter,
        isDark: isDark,
      ),
      _RecipientPickerBatchBar(
        selectedCount: selectedCount,
        totalFiltered: totalFiltered,
        allSelected: allSelected,
        onSelectAll: onSelectAll,
        onClearSelection: onClearSelection,
        accentColor: accentColor,
        isDark: isDark,
      ),
    ],
  );
}
