part of 'nano_business_catalog_tab.dart';

/// Acciones del catalogo; conserva callbacks y proveedores existentes.
extension _NanoBusinessCatalogActions on NanoBusinessCatalogTab {
  /// Comparte creación y edición y muestra si el inventario rechazó el cambio.
  Future<void> _editCatalogProduct(
    BuildContext context,
    BusinessFactsNotifier notifier, [
    BusinessProduct? initial,
  ]) async {
    final product = await ProductDialog.show(context, initial: initial);
    if (product == null || !context.mounted) return;
    final result = await notifier.upsertProduct(
      product,
      editing: initial != null,
    );
    if (result != BusinessProductSaveResult.saved && context.mounted) {
      final msg = switch (result) {
        BusinessProductSaveResult.duplicateName =>
          'Ya existe otro producto con ese nombre.',
        BusinessProductSaveResult.invalid =>
          'Revisa los datos del producto antes de guardar.',
        BusinessProductSaveResult.missing =>
          'La ficha ya no existe en el catálogo.',
        BusinessProductSaveResult.unavailable ||
        BusinessProductSaveResult.saved =>
          'No se pudo guardar. Inténtalo de nuevo.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// Pide confirmar el borrado de una ficha y muestra el resultado persistido.
  Future<void> _removeCatalogProduct(
    BuildContext context,
    BusinessFactsNotifier notifier,
    BusinessProduct product,
  ) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar ficha'),
        content: Text('¿Quitar «${product.name}» del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (accepted != true || !context.mounted) return;
    final saved = await notifier.removeProduct(product.id);
    if (!context.mounted) return;
    showBusinessNotice(
      context,
      saved ? 'Ficha eliminada.' : 'No se pudo eliminar la ficha.',
    );
  }
}
