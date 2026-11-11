part of 'nano_multimedia_composer.dart';

/// Conecta los selectores del botón + con el borrador que el usuario revisará.
extension _NanoMultimediaComposerCatalog on _NanoMultimediaComposerState {
  /// Solo el tipo seleccionado decide si se adjunta un informe o se prepara una ficha.
  void _pickCatalogItem(Object item) {
    switch (item) {
      case BusinessDocument():
        _attachLibraryDocument(item);
      case BusinessProduct():
        _addStoreProduct(item);
    }
  }

  /// Conserva el mensaje y los destinatarios si la preparación del documento falla.
  Future<void> _attachLibraryDocument(BusinessDocument document) async {
    await _handleMediaSelection(() async {
      try {
        final attachment = await NanoBroadcastAttachmentSources.document(
          document,
        );
        if (attachment != null) return attachment;
      } catch (_) {
        // La biblioteca puede cambiar entre la selección y la copia.
      }
      if (mounted) _showCatalogFeedback('No se pudo adjuntar el archivo.');
      return null;
    });
  }

  /// Añade una ficha comercial al texto existente y prepara su multimedia si está disponible.
  Future<void> _addStoreProduct(BusinessProduct product) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      NanoMultimediaDraft? media;
      try {
        media = await NanoBroadcastAttachmentSources.productMedia(product);
      } catch (_) {
        // Se conserva la ficha de texto si el medio ya no está disponible.
      }
      if (!mounted) return;
      final productName = product.name.trim();
      final currentTitle = _draft.headline.trim();
      final usesProductTitle =
          currentTitle.isEmpty || currentTitle == productName;
      final caption = BusinessStoreProductActions.formatProductCaption(
        product,
        includeTitle: !usesProductTitle,
      );
      final body = _draft.text.trim();
      if (currentTitle.isEmpty) _headlineController.text = productName;
      if (!body.contains(caption)) {
        _textController.text = [
          if (body.isNotEmpty) body,
          caption,
        ].join('\n\n');
      }
      if (media != null) {
        _updateDraft(_draft.withAttachment(media));
      } else if (product.imagePath?.trim().isNotEmpty == true) {
        _showCatalogFeedback(
          'Ficha preparada. El archivo del producto no está disponible.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Da feedback en la pantalla de Difusión tras cerrar el selector.
  void _showCatalogFeedback(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));
}
