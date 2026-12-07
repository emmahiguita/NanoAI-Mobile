// business_library_bottom_bar.dart
//
// QUÉ HACE:
// Barra contextual inferior de selección múltiple en Biblioteca: muestra el conteo real
// seleccionado, botón de envío/compartir y acciones secundarias (seleccionar todo / catálogo PDF).
//
// CÓMO FUNCIONA:
// - Reserva espacio adaptativo según orientación (`kNanoBarScrollReserve` / `Landscape`) cuando
//   se muestra dentro del shell con dock, y margen compacto en modo modal o selector de chat.
//
// POR QUÉ:
// Evita superposiciones con el dock flotante y corrige el estado "Seleccionar todo" al filtrar (< 100 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import 'business_library_bottom_actions.dart';

/// Resumen de archivos y acción real de envío. La selección vacía deshabilita
/// el botón; la superficie ligera hereda el tema sin otra capa de cristal.
class BusinessLibraryBottomBar extends StatelessWidget {
  const BusinessLibraryBottomBar({
    super.key,
    required this.totalCount,
    required this.totalSizeBytes,
    required this.selectedCount,
    this.allSelected = false,
    required this.isSelectionMode,
    required this.isChatPicker,
    this.isModal = false,
    required this.isDark,
    required this.canGenerate,
    required this.onSelectAll,
    required this.onSendSelected,
    required this.onGenerate,
  });
  final int totalCount, totalSizeBytes, selectedCount;
  final bool allSelected, isSelectionMode, isChatPicker, isModal, isDark, canGenerate;
  final VoidCallback onSelectAll, onSendSelected, onGenerate;

  @override
  Widget build(BuildContext context) {
    // Oculta la barra inferior redundante cuando no hay selección activa;
    // las acciones rápidas viven en la cabecera, los 3 puntos y pulsación larga.
    if (!isSelectionMode && selectedCount == 0) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final bottomReserve = isModal
        ? 10.0
        : (MediaQuery.orientationOf(context) == Orientation.landscape
              ? kNanoBarScrollReserveLandscape
              : kNanoBarScrollReserve);
    return SafeArea(
      top: false,
      minimum: EdgeInsets.fromLTRB(16, 6, 16, bottomReserve),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: isDark ? .26 : .45),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                selectedCount == 1
                    ? '1 seleccionado'
                    : '$selectedCount seleccionados',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (selectedCount > 0)
              FilledButton.icon(
                onPressed: onSendSelected,
                icon: const Icon(CupertinoIcons.paperplane_fill, size: 13),
                label: Text(
                  '${isChatPicker ? 'Enviar' : 'Compartir'} ($selectedCount)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
            BusinessLibraryBottomActions(
              allSelected: allSelected,
              canGenerate: canGenerate,
              onSelectAll: onSelectAll,
              onGenerate: onGenerate,
            ),
          ],
        ),
      ),
    );
  }
}
