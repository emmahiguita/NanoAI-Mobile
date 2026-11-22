part of 'business_store_product_detail_sheet.dart';

/// Nombre y precio no compiten en una fila: admiten valores largos sin recortes.
class _ProductDetailHeader extends StatelessWidget {
  const _ProductDetailHeader({required this.product});
  final BusinessProduct product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              product.category?.trim().isNotEmpty == true
                  ? product.category!.trim()
                  : 'Sin categoría',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            product.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            product.displayPriceLabel,
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          if (product.isBaseQuotePrice) ...[
            const SizedBox(height: 4),
            Text(
              'Precio base inicial · Cotización final según alcance e integraciones.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Una única fuente calcula disponibilidad. El SKU puede ocupar varias líneas.
class _ProductDetailStockRow extends StatelessWidget {
  const _ProductDetailStockRow({required this.product});
  final BusinessProduct product;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      BusinessStoreStockStatus(product: product),
      if (product.sku?.trim().isNotEmpty ?? false) ...[
        const SizedBox(height: 10),
        SelectableText(
          'Referencia: ${product.sku!.trim()}',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    ],
  );
}

/// Renderiza la descripción con formato Markdown profesional sin añadir relleno.
class _ProductDetailDescription extends StatelessWidget {
  const _ProductDetailDescription({required this.details});
  final String details;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Descripción', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      AdaptiveMarkdownRenderer(data: details.trim()),
    ],
  );
}

/// Las variantes son información del catálogo o niveles de cotización por complejidad.
class _ProductDetailVariants extends StatelessWidget {
  const _ProductDetailVariants({
    required this.variants,
    this.isBaseQuote = false,
  });
  final List<String> variants;
  final bool isBaseQuote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isBaseQuote
              ? 'Niveles de cotización según dificultad'
              : 'Opciones del producto',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: variants
              .map(
                (variant) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Text(variant, style: theme.textTheme.bodySmall),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
