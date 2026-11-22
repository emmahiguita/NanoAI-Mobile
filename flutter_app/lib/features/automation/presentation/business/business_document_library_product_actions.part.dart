part of 'business_document_library_dialog.dart';

/// Acciones del inventario real; la vitrina editorial no participa en este flujo.
extension _LibraryProductActions on _BusinessDocumentLibraryDialogState {
  /// Abre el formulario sin datos iniciales y guarda la ficha resultante.
  Future<void> _addProduct() => _saveProduct();

  /// Precarga la ficha y actualiza el mismo identificador tras confirmar.
  Future<void> _editProduct(BusinessProduct product) => _saveProduct(product);

  /// Persiste cambios por el dueño del inventario y refleja errores al operador.
  Future<void> _saveProduct([BusinessProduct? initial]) async {
    final product = await ProductDialog.show(context, initial: initial);
    if (product == null || !mounted) return;
    final result = await ref
        .read(businessFactsNotifierProvider.notifier)
        .upsertProduct(product, editing: initial != null);
    if (!mounted) return;
    if (result != BusinessProductSaveResult.saved) {
      final msg = switch (result) {
        BusinessProductSaveResult.duplicateName =>
          'Ya existe otro producto con ese nombre.',
        BusinessProductSaveResult.invalid =>
          'Revisa los datos del producto antes de guardar.',
        BusinessProductSaveResult.missing =>
          'La ficha ya no existe en el catálogo.',
        BusinessProductSaveResult.unavailable ||
        BusinessProductSaveResult.saved =>
          'No se pudo guardar la ficha. Inténtalo de nuevo.',
      };
      _msg(msg);
      return;
    }
    setState(() => _facts = ref.read(businessFactsNotifierProvider));
    _msg(initial == null ? 'Ficha agregada al catálogo' : 'Ficha actualizada');
  }

  /// Devuelve una ficha al chat o abre el selector conservando la tienda.
  Future<void> _shareProduct(BusinessProduct product) async {
    final send = widget.onSendProductToChat;
    if (send != null) {
      Navigator.of(context).pop();
      send(product);
      return;
    }
    await BusinessStoreProductActions.shareProduct(
      context: context,
      product: product,
    );
  }
}
