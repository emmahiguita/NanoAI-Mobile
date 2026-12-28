// business_document_library_dialog_actions.part.dart
//
// QUÉ HACE:
// Acciones operativas del diálogo de biblioteca: abrir, importar, compartir, generar PDF
// y gestionar productos de la tienda integrada (crear, editar, compartir foto y ficha).
//
// CÓMO FUNCIONA:
// - Persiste transaccionalmente las modificaciones de productos en SQLite vía `BusinessFactsStore`.
// - Despacha la foto real y la ficha enriquecida hacia WhatsApp, Telegram o el chat de Nano.
//
// POR QUÉ:
// Aplica el principio de responsabilidad única dividiendo la lógica de acciones en < 160 líneas.

part of 'business_document_library_dialog.dart';

extension _BusinessDocumentLibraryDialogActions
    on _BusinessDocumentLibraryDialogState {
  Future<void> _open(BusinessDocument document) async {
    if (widget.onSendToChat != null && _isSelectionMode) {
      _toggleSelection(document);
      return;
    }
    if (document.isPdf ||
        document.isEpub ||
        (document.isBook && document.sizeBytes > 256 * 1024)) {
      await LibraryBookReaderScreen.show(
        context,
        document: document,
        onBookSaved: _refresh,
      );
      return;
    }
    await BusinessDocumentPreviewViewer.show(
      context,
      document: document,
      onSaved: _refresh,
    );
  }

  Future<void> _saveCatalog() async {
    if (_busy || _facts.products.isEmpty) return;
    setState(() => _busy = true);
    try {
      final bytes = await CatalogPdfGenerator.generatePdfBytes(
        facts: _facts,
        businessName: _business,
      );
      await _library.saveBytes(
        bytes,
        _storageBusiness,
        _library.destinationCategory(_category),
        'catalogo_comercial',
      );
      await _refresh();
      if (mounted) _msg('Catálogo PDF guardado en la biblioteca');
    } on Object {
      if (mounted) _msg('No se pudo guardar el catálogo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importFile() async {
    if (_busy) return;
    final importedPdfs = <File>[];
    var importedCount = 0;
    var skippedCount = 0;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      for (final file in picked.files) {
        if (file.path != null) {
          final imported = await _library.importFile(
            file.path!,
            _storageBusiness,
            _library.destinationCategory(_category),
          );
          importedCount++;
          if (imported.path.toLowerCase().endsWith('.pdf')) {
            importedPdfs.add(imported);
          }
        } else {
          skippedCount++;
        }
      }
      await _refresh();
      if (mounted && importedCount == 0 && skippedCount > 0) {
        _msg('No se pudo acceder a la ruta local de los archivos elegidos');
      } else if (mounted && skippedCount > 0) {
        _msg(
          'Se importaron $importedCount archivo(s); $skippedCount no tenían ruta local',
        );
      }
    } on Object {
      if (mounted) _msg('No se pudo importar el archivo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    for (final pdf in importedPdfs) {
      if (!mounted) return;
      await _reviewPdfProducts(pdf);
    }
  }

  /// Extrae candidatos y exige aprobación antes de inyectarlos al agente.
  Future<void> _reviewPdfProducts(File pdf) async {
    try {
      final pages = await _BusinessDocumentLibraryDialogState._pdfText
          .extractPages(pdf.path);
      final proposals = [
        for (final page in pages)
          ..._BusinessDocumentLibraryDialogState._pdfProducts.extractFromText(
            documentName: pdf.uri.pathSegments.last,
            textContent: page.text,
            pageNumber: page.page,
          ),
      ];
      if (!mounted) return;
      if (proposals.isEmpty) {
        _msg('PDF guardado; no se detectaron productos con precio');
        return;
      }
      await PdfProductReviewDialog.show(
        context,
        documentTitle: pdf.uri.pathSegments.last,
        proposals: proposals,
        facts: _facts,
        onCommit: (approved) async {
          final ok = await ref
              .read(businessFactsNotifierProvider.notifier)
              .importProducts(approved);
          if (!ok || !mounted) {
            if (mounted) _msg('No se pudieron guardar los productos aprobados');
            return;
          }
          setState(() {
            _facts = ref.read(businessFactsNotifierProvider);
          });
          _msg('${approved.length} productos disponibles para Nano Negocio');
        },
      );
    } on Object {
      if (mounted) _msg('PDF guardado, pero no se pudo analizar su texto');
    }
  }

  void _toggleSelection(BusinessDocument document) => setState(() {
    if (!_selectedPaths.add(document.file.path)) {
      _selectedPaths.remove(document.file.path);
    }
  });

  Future<void> _sendSelected() async {
    final targets = _allDocuments
        .where((doc) => _selectedPaths.contains(doc.file.path))
        .toList();
    if (targets.isEmpty) {
      _msg('Selecciona al menos un archivo para enviar');
      return;
    }
    if (widget.onSendToChat != null) {
      widget.onSendToChat!(targets);
      if (mounted) Navigator.pop(context);
      return;
    }
    await BusinessDocumentActions.share(context: context, documents: targets);
  }

  void _msg(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
  );
}

