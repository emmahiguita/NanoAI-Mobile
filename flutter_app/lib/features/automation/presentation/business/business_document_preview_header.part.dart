// business_document_preview_header.part.dart
//
// QUÉ HACE:
// Barra superior unificada del visor y editor de documentos (`BusinessDocumentPreviewViewer`):
// muestra nombre, categoría/peso y acciones contextuales (Voltear 3D, Editar/Guardar, Copiar, Compartir y Cerrar).
//
// CÓMO FUNCIONA:
// - Cuando `isEditing` es verdadero, reemplaza los iconos de inspección por `Cancelar` y `Guardar`.
// - Centraliza el botón de cierre en la misma fila para eliminar la doble cabecera del modal.
//
// POR QUÉ:
// Mantiene el visor principal por debajo de 199 líneas y maximiza el espacio útil de lectura.

part of 'business_document_preview_viewer.dart';

class _DocumentPreviewHeader extends StatelessWidget {
  const _DocumentPreviewHeader({
    required this.document,
    required this.isText,
    required this.canEdit,
    required this.isTruncated,
    required this.isEditing,
    required this.saving,
    required this.onFlip,
    required this.onToggleEdit,
    required this.onSave,
    required this.onCancelEdit,
    required this.onCopy,
    required this.onShare,
    required this.onClose,
  });

  final BusinessDocument document;
  final bool isText, canEdit, isTruncated, isEditing, saving;
  final VoidCallback onFlip, onToggleEdit, onSave, onCancelEdit, onCopy, onShare, onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  document.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${document.category} · ${_formatSize(document.sizeBytes)}',
                  style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (isEditing) ...[
            TextButton(
              onPressed: saving ? null : onCancelEdit,
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: saving ? null : onSave,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              icon: const Icon(Icons.check_rounded, size: 16),
              label: Text(saving ? '...' : 'Guardar'),
            ),
          ] else ...[
            if (document.isBook)
              IconButton(
                tooltip: 'Leer libro completo',
                visualDensity: VisualDensity.compact,
                onPressed: () => LibraryBookReaderScreen.show(context, document: document),
                icon: const Icon(Icons.menu_book_rounded, size: 19),
              ),
            IconButton(
              tooltip: 'Voltear Libro 3D / Lectura',
              visualDensity: VisualDensity.compact,
              onPressed: onFlip,
              icon: const Icon(Icons.threesixty_rounded, size: 19),
            ),
            if (isText) ...[
              IconButton(
                tooltip: isTruncated
                    ? 'Solo lectura (archivo mayor a 512 KB)'
                    : 'Editar documento',
                visualDensity: VisualDensity.compact,
                onPressed: canEdit || isTruncated ? onToggleEdit : null,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: canEdit ? null : colors.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ),
              IconButton(
                tooltip: 'Copiar',
                visualDensity: VisualDensity.compact,
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 17),
              ),
            ],
            IconButton(
              tooltip: 'Compartir',
              visualDensity: VisualDensity.compact,
              onPressed: onShare,
              icon: const Icon(CupertinoIcons.share, size: 18),
            ),
          ],
          IconButton(
            tooltip: 'Cerrar',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(CupertinoIcons.xmark, size: 18),
          ),
        ],
      ),
    );
  }

  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1048576
      ? '${(bytes / 1024).toStringAsFixed(0)} KB'
      : '${(bytes / 1048576).toStringAsFixed(1)} MB';
}
