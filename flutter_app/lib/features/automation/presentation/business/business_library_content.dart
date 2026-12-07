import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../engine/business/business_document_library.dart';
import 'business_library_file_grid.dart';
import 'business_library_file_list.dart';
import 'business_library_folders_carousel.dart';
import 'business_library_toolbar.dart';

/// Contenido desplazable de la biblioteca, separado del marco modal.
class BusinessLibraryContent extends StatelessWidget {
  final String category, query, sortBy, fileType;
  final List<BusinessFolderInfo> folders;
  final List<BusinessDocument> documents;
  final Set<String> selectedPaths;
  final bool isSelectionMode, isGridView, isChatPicker, isModal;
  final ValueChanged<String> onCategory, onSortChange, onFileTypeChange;
  final ValueChanged<String> onRenameFolder, onDeleteFolder;
  final ValueChanged<BusinessDocument> onSelectDocument, onOpen, onShare;
  final ValueChanged<BusinessDocument> onAnalyzeDocument;
  final ValueChanged<BusinessDocument> onRenameDocument, onDeleteDocument;
  final VoidCallback onToggleSelectionMode, onToggleGridView, onShowAll;
  final VoidCallback? onDocumentSaved;

  const BusinessLibraryContent({
    super.key,
    required this.category,
    required this.query,
    required this.sortBy,
    required this.fileType,
    required this.folders,
    required this.documents,
    required this.selectedPaths,
    required this.isSelectionMode,
    required this.isGridView,
    required this.isChatPicker,
    this.isModal = false,
    required this.onCategory,
    required this.onSortChange,
    required this.onFileTypeChange,
    required this.onRenameFolder,
    required this.onDeleteFolder,
    required this.onSelectDocument,
    required this.onOpen,
    required this.onShare,
    required this.onAnalyzeDocument,
    required this.onRenameDocument,
    required this.onDeleteDocument,
    required this.onToggleSelectionMode,
    required this.onToggleGridView,
    required this.onShowAll,
    this.onDocumentSaved,
  });

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: BusinessLibraryToolbar(
          isDark: Theme.of(context).brightness == Brightness.dark,
          isGridView: isGridView,
          isSelectionMode: isSelectionMode,
          sortBy: sortBy,
          fileType: fileType,
          onToggleGridView: onToggleGridView,
          onToggleSelectionMode: onToggleSelectionMode,
          onSortChange: onSortChange,
          onFileTypeChange: onFileTypeChange,
        ),
      ),
      if (query.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: BusinessLibraryFoldersCarousel(
              folders: folders,
              selectedCategory: category,
              isDark: Theme.of(context).brightness == Brightness.dark,
              onCategory: onCategory,
              onRenameFolder: onRenameFolder,
              onDeleteFolder: onDeleteFolder,
            ),
          ),
        ),
      if (category != BusinessDocumentLibrary.allCategory || fileType != 'all' || query.isNotEmpty)
        _section(
          context,
          category == BusinessDocumentLibrary.allCategory ? 'Resultados filtrados' : category,
          onShowAll,
        ),
      if (documents.isEmpty)
        _empty(context)
      else if (isGridView)
        BusinessLibraryFileGrid(
          documents: documents,
          selectedPaths: selectedPaths,
          isSelectionMode: isSelectionMode,
          isDark: Theme.of(context).brightness == Brightness.dark,
          onSelectDocument: onSelectDocument,
          onOpen: onOpen,
          onShare: onShare,
          onAnalyzeDocument: onAnalyzeDocument,
          onRenameDocument: onRenameDocument,
          onDeleteDocument: onDeleteDocument,
          onDocumentSaved: onDocumentSaved,
        )
      else
        BusinessLibraryFileList(
          documents: documents,
          selectedPaths: selectedPaths,
          isSelectionMode: isSelectionMode,
          isChatPicker: isChatPicker,
          isDark: Theme.of(context).brightness == Brightness.dark,
          onSelectDocument: onSelectDocument,
          onOpen: onOpen,
          onShare: onShare,
          onAnalyzeDocument: onAnalyzeDocument,
          onRenameDocument: onRenameDocument,
          onDeleteDocument: onDeleteDocument,
          onDocumentSaved: onDocumentSaved,
        ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: (!isSelectionMode && selectedPaths.isEmpty && !isModal)
              ? (MediaQuery.orientationOf(context) == Orientation.landscape
                    ? kNanoBarScrollReserveLandscape
                    : kNanoBarScrollReserve)
              : 16,
        ),
      ),
    ],
  );

  Widget _section(BuildContext context, String text, VoidCallback? action) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 7, 12, 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (action != null)
            CupertinoButton(
              onPressed: action,
              minimumSize: const Size.square(30),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Ver todos',
                style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _empty(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(Icons.folder_open_rounded, size: 36, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            'No se encontraron archivos',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}
