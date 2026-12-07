import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import '../../engine/business/business_document_library.dart';
import '../../engine/business/business_product.dart';
import '../automation_visual_theme.dart';
import 'business_library_bottom_bar.dart';
import 'business_library_content.dart';
import 'business_library_header.dart';
import 'business_library_load_error.dart';
import 'business_library_search_bar.dart';
import 'business_library_section_tabs.dart';
import 'store/business_store_content.dart';

part 'business_library_contents.part.dart';

/// Renderiza archivos y productos en la misma página con una navegación común.
final class BusinessDocumentLibraryView extends StatelessWidget {
  final String title, category, query, sortBy, fileType;
  final List<BusinessFolderInfo> folders;
  final List<BusinessDocument> documents;
  final List<BusinessProduct> products;
  final BusinessLibrarySection section;
  final int allDocumentsCount, totalSizeBytes;
  final Set<String> selectedPaths;
  final bool isSelectionMode, isGridView, isChatPicker, busy, canGenerate;
  final String? loadError;
  final bool documentsOnly;
  final ValueChanged<BusinessLibrarySection> onSectionChanged;
  final ValueChanged<String> onCategory,
      onQuery,
      onSortChange,
      onFileTypeChange,
      onRenameFolder,
      onDeleteFolder;
  final ValueChanged<BusinessDocument> onSelectDocument,
      onOpen,
      onShare,
      onAnalyzeDocument,
      onRenameDocument,
      onDeleteDocument;
  final ValueChanged<BusinessProduct> onEditProduct, onShareProduct, onDeleteProduct;
  final VoidCallback onAddProduct,
      onToggleSelectionMode,
      onToggleGridView,
      onSelectAll,
      onSendSelected;
  final VoidCallback onCreateFolder,
      onImport,
      onGenerate,
      onClose,
      onRetry,
      onShowAll;

  const BusinessDocumentLibraryView({
    super.key, required this.title, this.documentsOnly = false,
    required this.category, required this.query, required this.sortBy,
    required this.fileType, required this.folders, required this.documents,
    required this.products, required this.section,
    required this.allDocumentsCount, required this.totalSizeBytes,
    required this.selectedPaths, required this.isSelectionMode,
    required this.isGridView, required this.isChatPicker,
    required this.busy, required this.canGenerate, required this.loadError,
    required this.onSectionChanged, required this.onCategory,
    required this.onQuery, required this.onSortChange,
    required this.onFileTypeChange, required this.onRenameFolder,
    required this.onDeleteFolder, required this.onSelectDocument,
    required this.onOpen, required this.onShare,
    required this.onAnalyzeDocument, required this.onRenameDocument,
    required this.onDeleteDocument, required this.onEditProduct,
    required this.onShareProduct, required this.onDeleteProduct, required this.onAddProduct,
    required this.onToggleSelectionMode, required this.onToggleGridView,
    required this.onSelectAll, required this.onSendSelected,
    required this.onCreateFolder, required this.onImport,
    required this.onGenerate, required this.onClose,
    required this.onRetry, required this.onShowAll,
  });

  /// Reserva el cristal para el selector exclusivo de documentos y usa el lienzo
  /// translúcido de Nano sin franjas negras inferiores detrás del dock flotante.
  @override
  Widget build(BuildContext context) {
    final content = _buildContent(context);
    if (documentsOnly) {
      return GlassSurface(
        interactive: false, padding: EdgeInsets.zero,
        borderWidth: 0, depth: 0, radius: 24, child: content,
      );
    }
    return Theme(
      data: AutomationVisual.theme(context),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: AutomationBackdrop()),
            SafeArea(
              top: true, bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: NanoBreakpoints.contentMaxWidth),
                  child: content,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Conserva controles, filtros y acciones al pasar de archivos a productos.
  Widget _buildContent(BuildContext context) {
    final isDocs = section == BusinessLibrarySection.documents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BusinessLibraryHeader(
          isDark: Theme.of(context).brightness == Brightness.dark,
          isChatPicker: isChatPicker,
          isStore: !isDocs,
          isPage: !documentsOnly,
          busy: busy,
          canGenerate: canGenerate,
          onCreateFolder: onCreateFolder,
          onImport: onImport,
          onGenerate: onGenerate,
          onAddProduct: onAddProduct,
          onClose: onClose,
        ),
        if (!documentsOnly)
          BusinessLibrarySectionTabs(
            currentSection: section,
            documentsCount: allDocumentsCount,
            productsCount: products.length,
            onSectionChanged: onSectionChanged,
          ),
        if (isDocs)
          BusinessLibrarySearchBar(
            query: query,
            isDark: Theme.of(context).brightness == Brightness.dark,
            onQuery: onQuery,
          ),
        if (busy)
          LinearProgressIndicator(
            minHeight: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        Expanded(
          child: isDocs && loadError != null
              ? BusinessLibraryLoadError(busy: busy, onRetry: onRetry)
              : (isDocs ? _docsContent() : _storeContent()),
        ),
        if (isDocs)
          BusinessLibraryBottomBar(
            totalCount: documents.length,
            totalSizeBytes: totalSizeBytes,
            selectedCount: selectedPaths.length,
            allSelected:
                documents.isNotEmpty &&
                documents.every((d) => selectedPaths.contains(d.file.path)),
            isSelectionMode: isSelectionMode,
            isChatPicker: isChatPicker,
            isModal: documentsOnly || isChatPicker,
            isDark: Theme.of(context).brightness == Brightness.dark,
            canGenerate: canGenerate,
            onSelectAll: onSelectAll,
            onSendSelected: onSendSelected,
            onGenerate: onGenerate,
          ),
      ],
    );
  }
}
