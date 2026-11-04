part of 'nano_multimedia_contact_picker_sheet.dart';

/// Reutiliza el buscador comun sin superponer el borde del tema a un contenedor.
class _RecipientPickerSearchBar extends StatelessWidget {
  const _RecipientPickerSearchBar({
    required this.searchController,
    required this.filter,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.isDark,
  });
  final TextEditingController searchController;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onClearFilter;
  final bool isDark;

  /// El controlador y la consulta siguen perteneciendo al selector de destinatarios.
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: NanoSearchField(
      controller: searchController,
      hint: 'Buscar contacto o grupo',
      onChanged: onFilterChanged,
    ),
  );
}

/// Acciones de lote ajustables al ancho y al texto ampliado del menu.
class _RecipientPickerBatchBar extends StatelessWidget {
  const _RecipientPickerBatchBar({
    required this.selectedCount,
    required this.totalFiltered,
    required this.allSelected,
    required this.onSelectAll,
    required this.onClearSelection,
    required this.accentColor,
    required this.isDark,
  });
  final int selectedCount, totalFiltered;
  final bool allSelected, isDark;
  final VoidCallback onSelectAll, onClearSelection;
  final Color accentColor;

  /// Calcula la etiqueta desde los contactos filtrados, no desde un conteo ajeno.
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$totalFiltered disponibles',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        if (totalFiltered > 0)
          TextButton(
            onPressed: onSelectAll,
            child: Text(allSelected ? 'Desmarcar todos' : 'Seleccionar todos'),
          ),
        if (selectedCount > 0)
          TextButton(onPressed: onClearSelection, child: const Text('Limpiar')),
      ],
    ),
  );
}
