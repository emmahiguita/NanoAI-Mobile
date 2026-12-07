// Barra de herramientas iOS adaptable: nunca fuerza todas las acciones en una fila.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'business_library_toolbar_menu.dart';

class BusinessLibraryToolbar extends StatelessWidget {
  final bool isDark, isGridView, isSelectionMode;
  final String sortBy, fileType;
  final VoidCallback onToggleGridView, onToggleSelectionMode;
  final ValueChanged<String> onSortChange, onFileTypeChange;

  const BusinessLibraryToolbar({
    super.key,
    required this.isDark,
    required this.isGridView,
    required this.isSelectionMode,
    required this.sortBy,
    required this.fileType,
    required this.onToggleGridView,
    required this.onToggleSelectionMode,
    required this.onSortChange,
    required this.onFileTypeChange,
  });

  /// Mantiene una sola fila compacta adaptable sin apilar cajas redundantes.
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: BoxDecoration(
      color: Theme.of(context)
          .colorScheme
          .surfaceContainerHighest
          .withValues(alpha: isDark ? .14 : .28),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        _viewControls(context),
        const SizedBox(width: 6),
        _selectionButton(context),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: BusinessLibraryToolbarMenu(
                    kind: BusinessLibraryMenuKind.sort,
                    value: sortBy,
                    onChanged: onSortChange,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: BusinessLibraryToolbarMenu(
                    kind: BusinessLibraryMenuKind.filter,
                    value: fileType,
                    onChanged: onFileTypeChange,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  /// Selector visual lista/cuadrícula con apariencia de segmented control.
  Widget _viewControls(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: .35),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _viewButton(context, CupertinoIcons.list_bullet, !isGridView),
        _viewButton(context, CupertinoIcons.square_grid_2x2, isGridView),
      ],
    ),
  );

  Widget _viewButton(BuildContext context, IconData icon, bool selected) {
    final colors = Theme.of(context).colorScheme;
    return CupertinoButton(
      onPressed: selected ? null : onToggleGridView,
      minimumSize: const Size.square(26),
      padding: EdgeInsets.zero,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        width: 28,
        height: 26,
        decoration: BoxDecoration(
          color: selected
              ? colors.primaryContainer.withValues(alpha: isDark ? .85 : .95)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 13,
          color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
        ),
      ),
    );
  }

  /// Activa selección explícitamente con icono compacto para evitar desbordes.
  Widget _selectionButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: isSelectionMode ? 'Cancelar selección' : 'Seleccionar archivos',
      child: CupertinoButton(
        onPressed: onToggleSelectionMode,
        minimumSize: const Size.square(32),
        padding: EdgeInsets.zero,
        child: Container(
          width: 32,
          height: 30,
          decoration: BoxDecoration(
            color: isSelectionMode
                ? colors.primaryContainer.withValues(alpha: .75)
                : colors.surface.withValues(alpha: .35),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isSelectionMode
                ? CupertinoIcons.check_mark_circled_solid
                : CupertinoIcons.check_mark_circled,
            size: 16,
            color: isSelectionMode
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
