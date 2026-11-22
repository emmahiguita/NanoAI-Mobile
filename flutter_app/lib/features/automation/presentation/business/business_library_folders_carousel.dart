// business_library_folders_carousel.dart
// QUÉ HACE: Lista organizada y minimizable de carpetas comerciales con conteo y menú CRUD.
// CÓMO: Inicia minimizada en una fila compacta; al expandir, muestra filas limpias sin bordes pesados.
// POR QUÉ: Aprovecha el espacio vertical y mantiene el archivo < 190 líneas.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../engine/business/business_document_library.dart';
import 'business_library_folder_actions.dart';

class BusinessLibraryFoldersCarousel extends StatefulWidget {
  final List<BusinessFolderInfo> folders;
  final bool isDark;
  final ValueChanged<String> onCategory;
  final ValueChanged<String> onRenameFolder;
  final ValueChanged<String> onDeleteFolder;

  const BusinessLibraryFoldersCarousel({
    super.key,
    required this.folders,
    required this.isDark,
    required this.onCategory,
    required this.onRenameFolder,
    required this.onDeleteFolder,
  });

  @override
  State<BusinessLibraryFoldersCarousel> createState() =>
      _BusinessLibraryFoldersCarouselState();
}

class _BusinessLibraryFoldersCarouselState
    extends State<BusinessLibraryFoldersCarousel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (widget.folders.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.folder_outlined, size: 15, color: colors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(
                    'Carpetas (${widget.folders.length})',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _expanded ? 'Ocultar' : 'Ver lista',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                    size: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Container(
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(
                  alpha: widget.isDark ? .14 : .28,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < widget.folders.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        indent: 38,
                        color: colors.outlineVariant.withValues(alpha: 0.22),
                      ),
                    _FolderListRow(
                      folder: widget.folders[i],
                      color: _folderColor(widget.folders[i].name),
                      onOpen: widget.onCategory,
                      onRename: widget.onRenameFolder,
                      onDelete: widget.onDeleteFolder,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Color _folderColor(String name) => switch (name.toLowerCase()) {
    'catálogos' || 'catalogos' => const Color(0xFF278CFF),
    'servicios' => const Color(0xFF9B5CF6),
    'clientes' => const Color(0xFF29D58B),
    'cotizaciones' => const Color(0xFFF59E0B),
    'imágenes' || 'imagenes' => const Color(0xFFFFC84D),
    _ => const Color(0xFF64748B),
  };
}

/// Fila compacta de carpeta con icono pequeño, conteo singular/plural y menú.
class _FolderListRow extends StatelessWidget {
  final BusinessFolderInfo folder;
  final Color color;
  final ValueChanged<String> onOpen, onRename, onDelete;

  const _FolderListRow({
    required this.folder,
    required this.color,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count = folder.itemCount;
    final countLabel = count == 1 ? '1 elemento' : '$count elementos';
    final name = folder.name.isEmpty
        ? folder.name
        : '${folder.name[0].toUpperCase()}${folder.name.substring(1)}';

    return InkWell(
      onTap: () => onOpen(folder.name),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Icons.folder_rounded, color: color, size: 14),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              countLabel,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(width: 4),
            BusinessLibraryFolderActions(
              folderName: folder.name,
              onOpen: onOpen,
              onRename: onRename,
              onDelete: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
