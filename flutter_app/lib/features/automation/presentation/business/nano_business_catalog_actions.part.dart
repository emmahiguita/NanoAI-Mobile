// nano_business_catalog_actions.part.dart
//
// QUÉ HACE:
// Implementa la fila visual de cada producto y las acciones de crear, editar y eliminar
// fichas del catálogo en Nano Negocios.
//
// CÓMO FUNCIONA:
// Extiende `_CatalogTabState` compartiendo el mismo archivo padre (`part of`).
//
// POR QUÉ EXISTE:
// Mantiene `nano_business_catalog_tab.dart` limpio y estrictamente < 200 líneas (SRP).

part of 'nano_business_catalog_tab.dart';

/// Acciones y fila de producto del catálogo; conserva callbacks y proveedores existentes.
extension _NanoBusinessCatalogActions on _CatalogTabState {
  /// Muestra la disponibilidad en una ficha con acciones en la esquina superior.
  Widget _productRow(
    BuildContext context,
    BusinessFactsNotifier notifier,
    BusinessProduct product,
  ) {
    final stock = switch (product.stock) {
      _ when !product.isAvailable => 'Pausado',
      0 => 'Agotado',
      final count? => 'Existencias: $count',
      null => 'Disponible',
    };
    return SettingsRow(
      key: ValueKey(product.id),
      icon: product.isAvailable
          ? CupertinoIcons.tag
          : CupertinoIcons.pause_circle,
      title: product.name,
      subtitle: [
        product.priceLabel,
        stock,
        if (product.category?.trim().isNotEmpty == true)
          product.category!.trim(),
      ].join(' · '),
      onTap: () => _editCatalogProduct(context, notifier, product),
      cornerMenu: NanoCornerMenu<_ProductAction>(
        tooltip: 'Acciones de ${product.name}',
        onSelected: (action) {
          switch (action) {
            case _ProductAction.promote:
              NanoPromoComposerDialog.show(
                context,
                initialTitle: product.name,
                initialBenefit: '${product.priceLabel} · $stock',
              );
            case _ProductAction.remove:
              _removeCatalogProduct(context, notifier, product);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _ProductAction.promote,
            child: Text('Crear promoción'),
          ),
          PopupMenuItem(
            value: _ProductAction.remove,
            child: Text('Eliminar ficha'),
          ),
        ],
      ),
    );
  }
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
      showBusinessNotice(context, msg);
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
