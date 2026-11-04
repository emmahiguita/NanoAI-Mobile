part of 'business_document_library_dialog.dart';

/// Acciones del inventario real; la vitrina editorial no participa en este flujo.
extension _LibraryProductActions on _BusinessDocumentLibraryDialogState {
  /// Abre el formulario sin datos iniciales y guarda la ficha resultante.
  Future<void> _addProduct() => _saveProduct();

  /// Precarga la ficha y actualiza el mismo identificador tras confirmar.
  Future<void> _editProduct(BusinessProduct product) => _saveProduct(product);

  /// Persiste cambios por el dueño del inventario y refleja errores al operador.
  Future<void> _saveProduct([BusinessProduct? initial]) async {
    final product = await showDialog<BusinessProduct>(
      context: context,
      useRootNavigator: true,
      builder: (_) => ProductDialog(initial: initial),
    );
    if (product == null || !mounted) return;
    final saved = await ref
        .read(businessFactsNotifierProvider.notifier)
        .upsertProduct(product);
    if (!mounted) return;
    if (!saved) {
      _msg('No se pudo guardar la ficha. Revisa que el nombre sea único.');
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
