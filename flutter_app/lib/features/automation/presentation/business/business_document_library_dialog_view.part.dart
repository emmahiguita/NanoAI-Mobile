// business_document_library_dialog_view.part.dart
//
// QUÉ HACE:
// Conexión visual del diálogo de biblioteca: enlaza el estado con `BusinessDocumentLibraryView`.
//
// CÓMO FUNCIONA:
// - Pasa propiedades reactivas de archivos, carpetas, filtros y catálogo de productos a la vista.
// - Conecta los callbacks de navegación, selección, tienda y acciones de documento.
//
// POR QUÉ:
// Mantiene dividida la implementación del widget dialog en archivos menores a 140 líneas.

part of 'business_document_library_dialog.dart';

extension _BusinessDocumentLibraryDialogView
    on _BusinessDocumentLibraryDialogState {
  int get _totalSize => _allDocuments.fold<int>(0, (sum, d) => sum + d.sizeBytes);

  List<BusinessDocument> get _visibleDocuments {
    final q = _query.toLowerCase().trim();
    final list = _documents.where((d) {
      final mQ =
          q.isEmpty ||
          d.name.toLowerCase().contains(q) ||
          d.category.toLowerCase().contains(q);
      final mT = switch (_fileType) {
        'pdf' => d.isPdf,
        'sheet' => d.isSheet,
        'image' => d.isImage,
        'video' => d.isVideo,
        _ => true,
      };
      return mQ && mT;
    }).toList();
    switch (_sortBy) {
      case 'name':
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case 'size':
        list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
      default:
        list.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    }
    return list;
  }

  Widget _buildLibrary(BuildContext context) => BusinessDocumentLibraryView(
    title: _business,
    documentsOnly: widget.documentsOnly,
    category: _category,
    folders: _folders,
    query: _query,
    documents: _visibleDocuments,
    products: _facts.products,
    section: _section,
    allDocumentsCount: _allDocuments.length,
    totalSizeBytes: _totalSize,
    selectedPaths: _selectedPaths,
    isSelectionMode: _isSelectionMode,
    isGridView: _isGridView,
    isChatPicker:
        widget.onSendToChat != null || widget.onSendProductToChat != null,
    sortBy: _sortBy,
    fileType: _fileType,
    loadError: _loadError,
    busy: _busy,
    canGenerate: _facts.products.isNotEmpty,
    onSectionChanged: (sec) => setState(() => _section = sec),
    onCategory: (value) async {
      setState(() => _category = value);
      await _refresh();
    },
    onQuery: (value) => setState(() => _query = value),
    onToggleSelectionMode: () => setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedPaths.clear();
    }),
    onToggleGridView: () => setState(() => _isGridView = !_isGridView),
    onSortChange: (value) => setState(() => _sortBy = value),
    onFileTypeChange: (value) => setState(() => _fileType = value),
    onShowAll: _resetScope,
    onSelectDocument: _toggleSelection,
    onSelectAll: () => setState(() {
      final visible = _visibleDocuments;
      final allVisibleSelected =
          visible.isNotEmpty &&
          visible.every((doc) => _selectedPaths.contains(doc.file.path));
      if (allVisibleSelected) {
        _selectedPaths.removeAll(visible.map((doc) => doc.file.path));
      } else {
        _selectedPaths.addAll(visible.map((doc) => doc.file.path));
      }
    }),
    onSendSelected: _sendSelected,
    onCreateFolder: () => BusinessFolderActions.createFolder(
      context: context,
      library: _library,
      business: _storageBusiness,
      onCreated: _refresh,
    ),
    onRenameFolder: (name) => BusinessFolderActions.renameFolder(
      context: context,
      library: _library,
      business: _storageBusiness,
      oldName: name,
      onRenamed: () => _folderChanged(name),
    ),
    onDeleteFolder: (name) => BusinessFolderActions.deleteFolder(
      context: context,
      library: _library,
      business: _storageBusiness,
      folderName: name,
      onDeleted: () => _folderChanged(name),
    ),
    onImport: _importFile,
    onGenerate: _saveCatalog,
    onOpen: _open,
    onShare: _share,
    onAnalyzeDocument: (doc) => _reviewPdfProducts(doc.file),
    onRenameDocument: (doc) => BusinessDocumentActions.rename(
      context: context,
      library: _library,
      document: doc,
      onRenamed: _refresh,
    ),
    onDeleteDocument: (doc) => BusinessDocumentActions.delete(
      context: context,
      library: _library,
      document: doc,
      onDeleted: _refresh,
    ),
    onAddProduct: _addProduct,
    onEditProduct: _editProduct,
    onShareProduct: _shareProduct,
    onDeleteProduct: _deleteProduct,
    onClose: () {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        GoRouter.of(context).go('/dashboard');
      }
    },
    onRetry: _refresh,
  );

  Future<void> _resetScope() async {
    setState(() {
      _category = BusinessDocumentLibrary.allCategory;
      _query = '';
      _fileType = 'all';
    });
    await _refresh();
  }

  Future<void> _folderChanged(String name) async {
    if (_category == name) _category = BusinessDocumentLibrary.allCategory;
    await _refresh();
  }

  void _share(BusinessDocument doc) {
    if (widget.onSendToChat != null) {
      widget.onSendToChat!([doc]);
      Navigator.pop(context);
    } else {
      BusinessDocumentActions.share(context: context, documents: [doc]);
    }
  }
}
