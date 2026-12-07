import 'package:flutter/material.dart';
import '../../../engine/business/business_product.dart';
import 'business_store_media_view.dart';
import 'business_store_product_menu.dart';
import 'business_store_stock_status.dart';

/// Fila de catálogo con miniatura, datos de la oferta y acciones reales.
class BusinessStoreProductListRow extends StatelessWidget {
  const BusinessStoreProductListRow({
    super.key,
    required this.product,
    required this.onTap,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final BusinessProduct product;
  final ValueChanged<BusinessProduct> onTap, onEdit, onShare, onDelete;

  /// Da prioridad al título y permite que precio y estado se repartan en líneas.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = product.category?.trim() ?? '';
    final sku = product.sku?.trim() ?? '';
    final metadata = [
      if (category.isNotEmpty) category,
      if (sku.isNotEmpty) sku,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => onTap(product),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Hero(
                  tag: 'store_product_${identityHashCode(product)}',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: BusinessStoreMediaView(
                      mediaPath: (product.imagePath ?? '').trim().isNotEmpty
                          ? product.imagePath
                          : (product.mediaPaths.isNotEmpty
                              ? product.mediaPaths.first
                              : null),
                      width: 76,
                      height: 76,
                      fit: BoxFit.contain,
                      borderRadius: BorderRadius.circular(12),
                      showVideoBadge: false,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (metadata.isNotEmpty)
                        Text(
                          metadata,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (product.details.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            product.details.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            product.displayPriceLabel,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          BusinessStoreStockStatus(product: product),
                        ],
                      ),
                    ],
                  ),
                ),
                BusinessStoreProductMenu(
                  product: product,
                  onOpen: onTap,
                  onEdit: onEdit,
                  onShare: onShare,
                  onDelete: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
