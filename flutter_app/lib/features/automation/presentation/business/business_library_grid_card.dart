import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme, ColorScheme;
import '../../engine/business/business_document_library.dart';
import 'business_3d_file_preview.dart';
import 'business_library_grid_actions.dart';
import 'pdf_document_thumbnail.dart';

/// Tarjeta iOS de archivo: previsualización, jerarquía textual y acciones.
class BusinessLibraryGridCard extends StatelessWidget {
  final BusinessDocument document;
  final bool selected, isSelectionMode, isDark;
  final ValueChanged<BusinessDocument> onSelect, onOpen, onShare;
  final ValueChanged<BusinessDocument> onAnalyze;
  final ValueChanged<BusinessDocument> onRename, onDelete;

  const BusinessLibraryGridCard({
    super.key,
    required this.document,
    required this.selected,
    required this.isSelectionMode,
    required this.isDark,
    required this.onSelect,
    required this.onOpen,
    required this.onShare,
    required this.onAnalyze,
    required this.onRename,
    required this.onDelete,
  });

  /// Separa nombre, categoria y vista previa dentro de la tarjeta.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer.withValues(alpha: .5)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: CupertinoButton(
        onPressed: () =>
            isSelectionMode ? onSelect(document) : onOpen(document),
        minimumSize: Size.zero,
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (isSelectionMode)
                  CupertinoButton(
                    onPressed: () => onSelect(document),
                    minimumSize: const Size.square(32),
                    padding: EdgeInsets.zero,
                    child: Icon(
                      selected
                          ? CupertinoIcons.check_mark_circled_solid
                          : CupertinoIcons.circle,
                      size: 20,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  )
                else
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _sizeBadge(colors),
                    ),
                  ),
                if (isSelectionMode) const Spacer(),
                BusinessLibraryGridActions(
                  document: document,
                  onOpen: onOpen,
                  onShare: onShare,
                  onAnalyze: onAnalyze,
                  onRename: onRename,
                  onDelete: onDelete,
                ),
              ],
            ),
            Expanded(child: _thumbnail()),
            const SizedBox(height: 4),
            Text(
              document.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _title(document.category),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// La etiqueta mantiene el tamaño fuera del bloque de nombre y categoría.
  Widget _sizeBadge(ColorScheme colors) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: colors.surface.withValues(alpha: .4),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      _formatSize(document.sizeBytes),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colors.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  /// Usa miniatura real cuando existe; conserva fallback para otros formatos.
  Widget _thumbnail() {
    if (document.isPdf) {
      return Center(
        child: PdfDocumentThumbnail(document: document, width: 72, height: 96),
      );
    }
    if (document.isImage && File(document.file.path).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          document.file,
          width: double.infinity,
          height: 94,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() =>
      Business3dFilePreview(document: document, isDark: isDark);

  String _title(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1048576
      ? '${(bytes / 1024).toStringAsFixed(0)} KB'
      : '${(bytes / 1048576).toStringAsFixed(1)} MB';
}
