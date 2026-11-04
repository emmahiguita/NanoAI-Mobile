part of 'nano_business_catalog_tab.dart';

/// Acciones del catalogo; conserva callbacks y proveedores existentes.
extension _NanoBusinessCatalogActions on NanoBusinessCatalogTab {
  /// Comparte creación y edición y muestra si el inventario rechazó el cambio.
  Future<void> _editCatalogProduct(
    BuildContext context,
    BusinessFactsNotifier notifier, [
    BusinessProduct? initial,
  ]) async {
    final product = await showDialog<BusinessProduct>(
      context: context,
      useRootNavigator: true,
      builder: (_) => ProductDialog(initial: initial),
    );
    if (product == null || !context.mounted) return;
    final saved = await notifier.upsertProduct(product);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Revisa que el nombre sea único.'),
        ),
      );
    }
  }

  /// Usa la misma edición validada desde el botón de alta.
  Widget _buildAddButton(
    BuildContext context,
    AutomationVisualPalette visual,
    BusinessFactsNotifier notifier,
  ) => FilledButton.icon(
    onPressed: () => _editCatalogProduct(context, notifier),
    icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
    label: const Text('Agregar manual', style: TextStyle(fontSize: 12)),
    style: FilledButton.styleFrom(
      backgroundColor: visual.accent,
      foregroundColor: visual.isDark ? Colors.black : Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget _buildConnectButton(
    BuildContext context,
    AutomationVisualPalette visual,
  ) => OutlinedButton.icon(
    onPressed: () => BusinessConnectorsSheet.show(context),
    icon: const Icon(Icons.hub_rounded, size: 16),
    label: const Text('Conectar datos', style: TextStyle(fontSize: 12)),
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 9),
      side: BorderSide(color: visual.accent.withValues(alpha: 0.6)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget _buildPdfButton(BuildContext context, BusinessFacts facts) =>
      FilledButton.tonalIcon(
        onPressed: () => CatalogPdfPreviewDialog.show(context, facts),
        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
        label: const Text('Catálogo en PDF', style: TextStyle(fontSize: 12)),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
}
