// business_library_folders_carousel.dart
//
// QUÉ HACE:
// Barra horizontal compacta de chips de carpetas (`Todas` + cada carpeta comercial con conteo)
// que reemplaza el bloque colapsable vertical para ahorrar altura y agilizar el filtrado en 1 toque.
//
// CÓMO FUNCIONA:
// - Al tocar un chip, filtra instantáneamente la categoría activa (`onCategory`).
// - Al mantener presionado (`onLongPress`) sobre una carpeta, abre el menú CRUD (`Renombrar` / `Eliminar`).
//
// POR QUÉ:
// Elimina espacio vertical desperdiciado y ofrece una navegación visual limpia y profesional (< 199 líneas).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../engine/business/business_document_library.dart';
import 'business_library_action_menu.dart';

class BusinessLibraryFoldersCarousel extends StatelessWidget {
  final List<BusinessFolderInfo> folders;
  final String selectedCategory;
  final bool isDark;
  final ValueChanged<String> onCategory, onRenameFolder, onDeleteFolder;

  const BusinessLibraryFoldersCarousel({
    super.key,
    required this.folders,
    this.selectedCategory = BusinessDocumentLibrary.allCategory,
    required this.isDark,
    required this.onCategory,
    required this.onRenameFolder,
    required this.onDeleteFolder,
  });

  @override
  Widget build(BuildContext context) {
    if (folders.isEmpty) return const SizedBox.shrink();
    final allSelected = selectedCategory == BusinessDocumentLibrary.allCategory;

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: folders.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _FolderChip(
              label: 'Todas',
              color: Theme.of(context).colorScheme.primary,
              selected: allSelected,
              isDark: isDark,
              onTap: () => onCategory(BusinessDocumentLibrary.allCategory),
            );
          }
          final folder = folders[index - 1];
          final name = folder.name.isEmpty
              ? folder.name
              : '${folder.name[0].toUpperCase()}${folder.name.substring(1)}';
          return _FolderChip(
            label: '$name · ${folder.itemCount}',
            color: _folderColor(folder.name),
            selected: selectedCategory == folder.name,
            isDark: isDark,
            onTap: () => onCategory(folder.name),
            onLongPress: () => _showFolderMenu(context, folder.name),
          );
        },
      ),
    );
  }

  /// Abre el menú contextual de carpeta (Abrir, Renombrar, Eliminar) al mantener presionado.
  Future<void> _showFolderMenu(BuildContext context, String folderName) async {
    HapticFeedback.mediumImpact();
    final action = await showBusinessLibraryMenu(
      context,
      title: folderName,
      options: const [
        BusinessLibraryOption('open', 'Abrir carpeta'),
        BusinessLibraryOption('rename', 'Renombrar'),
        BusinessLibraryOption('delete', 'Eliminar', destructive: true),
      ],
    );
    if (!context.mounted) return;
    if (action == 'open') onCategory(folderName);
    if (action == 'rename') onRenameFolder(folderName);
    if (action == 'delete') onDeleteFolder(folderName);
  }

  Color _folderColor(String name) => switch (name.toLowerCase()) {
    'catálogos' || 'catalogos' => const Color(0xFF278CFF),
    'servicios' => const Color(0xFF14B8A6),
    'clientes' => const Color(0xFF29D58B),
    'cotizaciones' => const Color(0xFFF59E0B),
    'imágenes' || 'imagenes' => const Color(0xFFFFC84D),
    _ => const Color(0xFF64748B),
  };
}

class _FolderChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected, isDark;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FolderChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.isDark,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? color.withValues(alpha: isDark ? 0.24 : 0.16)
                  : colors.surfaceContainerHighest.withValues(alpha: isDark ? 0.18 : 0.34),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? color.withValues(alpha: 0.55)
                    : colors.outlineVariant.withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.onSurface : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
