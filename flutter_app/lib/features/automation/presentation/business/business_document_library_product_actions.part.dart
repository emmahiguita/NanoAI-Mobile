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

  /// Elimina una ficha de producto o servicio tras confirmación y limpia su multimedia local.
  Future<void> _deleteProduct(BusinessProduct product) async {
    final label = product.treatsAsService ? 'servicio' : 'producto';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Eliminar $label'),
        content: Text(
          '¿Eliminar "${product.name}"? También se eliminarán sus archivos guardados en la tienda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ref
        .read(businessFactsNotifierProvider.notifier)
        .removeProduct(product.id);
    if (!mounted) return;
    if (!ok) {
      _msg('No se pudo eliminar la ficha. Inténtalo de nuevo.');
      return;
    }
    await StoreMediaStorage.deleteProductMedia(product.id);
    if (!mounted) return;
    setState(() => _facts = ref.read(businessFactsNotifierProvider));
    _msg('Ficha eliminada del catálogo');
  }
}
