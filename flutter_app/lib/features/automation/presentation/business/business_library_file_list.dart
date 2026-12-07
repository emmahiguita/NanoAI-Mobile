import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../engine/business/business_document_library.dart';
import 'business_library_file_actions.dart';
import 'business_library_file_thumbnail.dart';

/// Lista compacta iOS: datos a la izquierda y acciones reales sin submenús duplicados.
class BusinessLibraryFileList extends StatelessWidget {
  final List<BusinessDocument> documents;
  final Set<String> selectedPaths;
  final bool isSelectionMode, isChatPicker, isDark;
  final ValueChanged<BusinessDocument> onSelectDocument, onOpen, onShare;
  final ValueChanged<BusinessDocument> onAnalyzeDocument;
  final ValueChanged<BusinessDocument> onRenameDocument, onDeleteDocument;
  final VoidCallback? onDocumentSaved;

  const BusinessLibraryFileList({
    super.key,
    required this.documents,
    required this.selectedPaths,
    required this.isSelectionMode,
    required this.isChatPicker,
    required this.isDark,
    required this.onSelectDocument,
    required this.onOpen,
    required this.onShare,
    required this.onAnalyzeDocument,
    required this.onRenameDocument,
    required this.onDeleteDocument,
    this.onDocumentSaved,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      sliver: SliverList.builder(
        itemCount: documents.length,
        itemBuilder: (_, index) {
          final doc = documents[index];
          final selected = selectedPaths.contains(doc.file.path);
          return Container(
            constraints: const BoxConstraints(minHeight: 54),
            margin: const EdgeInsets.only(bottom: 5),
            decoration: BoxDecoration(
              color: selected
                  ? colors.primaryContainer.withValues(alpha: .48)
                  : colors.surfaceContainerHighest.withValues(alpha: isDark ? .14 : .30),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? colors.primary.withValues(alpha: 0.65)
                    : colors.outlineVariant.withValues(alpha: isDark ? 0.16 : 0.22),
                width: 0.7,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isSelectionMode ? () => onSelectDocument(doc) : () => onOpen(doc),
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  BusinessLibraryFileActions.showMenu(
                    context,
                    document: doc,
                    onOpen: onOpen,
                    onShare: onShare,
                    onRename: onRenameDocument,
                    onDelete: onDeleteDocument,
                    onAnalyze: onAnalyzeDocument,
                    onDocumentSaved: onDocumentSaved,
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    children: [
                      if (isSelectionMode) ...[
                        SizedBox(
                          width: 24,
                          child: Checkbox(
                            value: selected,
                            onChanged: (_) => onSelectDocument(doc),
                            activeColor: colors.primary,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      BusinessLibraryFileThumbnail(document: doc),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: colors.onSurface,
                                fontSize: 13.5,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_title(doc.category)} · ${_formatSize(doc.sizeBytes)} · ${_formatDate(doc.modifiedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: colors.onSurfaceVariant,
                                fontSize: 11.5,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isSelectionMode)
                        BusinessLibraryFileActions(
                          document: doc,
                          onOpen: onOpen,
                          onShare: onShare,
                          onAnalyze: onAnalyzeDocument,
                          onRename: onRenameDocument,
                          onDelete: onDeleteDocument,
                          onDocumentSaved: onDocumentSaved,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _title(String value) => value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
  String _formatSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1048576
      ? '${(bytes / 1024).toStringAsFixed(0)} KB'
      : '${(bytes / 1048576).toStringAsFixed(1)} MB';
  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year % 100}';
}
