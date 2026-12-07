import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Theme, ColorScheme;
import 'package:flutter/services.dart';
import '../../engine/business/business_document_library.dart';
import 'business_3d_file_preview.dart';
import 'business_library_file_actions.dart';
import 'pdf_document_thumbnail.dart';

/// Tarjeta iOS de archivo: previsualización, jerarquía textual y acciones.
class BusinessLibraryGridCard extends StatelessWidget {
  final BusinessDocument document;
  final bool selected, isSelectionMode, isDark;
  final ValueChanged<BusinessDocument> onSelect, onOpen, onShare;
  final ValueChanged<BusinessDocument> onAnalyze;
  final ValueChanged<BusinessDocument> onRename, onDelete;
  final VoidCallback? onDocumentSaved;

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
    this.onDocumentSaved,
  });

  /// Separa nombre, categoria y vista previa dentro de la tarjeta.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        BusinessLibraryFileActions.showMenu(
          context,
          document: document,
          onOpen: onOpen,
          onShare: onShare,
          onRename: onRename,
          onDelete: onDelete,
          onAnalyze: onAnalyze,
          onDocumentSaved: onDocumentSaved,
        );
      },
      child: DecoratedBox(
      decoration: BoxDecoration(
        color: selected
            ? colors.primaryContainer.withValues(alpha: .48)
            : colors.surfaceContainerHighest.withValues(alpha: isDark ? .14 : .34),
        borderRadius: BorderRadius.circular(14),
        border: selected
            ? Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.65),
                width: 1.0,
              )
            : null,
      ),
      child: CupertinoButton(
        onPressed: () =>
            isSelectionMode ? onSelect(document) : onOpen(document),
        minimumSize: Size.zero,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (isSelectionMode)
                  CupertinoButton(
                    onPressed: () => onSelect(document),
                    minimumSize: const Size.square(28),
                    padding: EdgeInsets.zero,
                    child: Icon(
                      selected
                          ? CupertinoIcons.check_mark_circled_solid
                          : CupertinoIcons.circle,
                      size: 17,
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
                BusinessLibraryFileActions(
                  document: document,
                  onOpen: onOpen,
                  onShare: onShare,
                  onAnalyze: onAnalyze,
                  onRename: onRename,
                  onDelete: onDelete,
                  onDocumentSaved: onDocumentSaved,
                ),
              ],
            ),
            Expanded(child: _thumbnail()),
            const SizedBox(height: 6),
            Text(
              document.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: colors.onSurface,
                fontSize: 13,
                height: 1.22,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _title(document.category),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: colors.onSurfaceVariant,
                fontSize: 11,
                height: 1.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  /// La etiqueta mantiene el tamaño fuera del bloque de nombre y categoría.
  Widget _sizeBadge(ColorScheme colors) => Text(
    _formatSize(document.sizeBytes),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: 'Inter',
      color: colors.onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
  );

  /// Usa miniatura real cuando existe; ajusta sin desborde en cualquier escala.
  Widget _thumbnail() {
    if (document.isPdf) {
      return Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: PdfDocumentThumbnail(document: document, width: 58, height: 74),
        ),
      );
    }
    if (document.isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          document.file,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Center(
    child: FittedBox(
      fit: BoxFit.contain,
      child: Business3dFilePreview(document: document, isDark: isDark),
    ),
  );

  String _title(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1048576
      ? '${(bytes / 1024).toStringAsFixed(0)} KB'
      : '${(bytes / 1048576).toStringAsFixed(1)} MB';
}
