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
  });

  final BusinessProduct product;
  final ValueChanged<BusinessProduct> onTap, onEdit, onShare;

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
                BusinessStoreMediaView(
                  mediaPath: product.imagePath,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(10),
                  showVideoBadge: false,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name, style: theme.textTheme.titleSmall),
                      if (metadata.isNotEmpty)
                        Text(
                          metadata,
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
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            product.priceLabel,
                            style: theme.textTheme.labelLarge,
                          ),
                          BusinessStoreStockStatus(
                            product: product,
                            compact: true,
                          ),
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
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
