import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

import '../../../engine/business/business_product.dart';
import 'business_store_media_view.dart';
import 'business_store_product_menu.dart';
import 'business_store_stock_status.dart';

/// Abre la ficha desde la tarjeta y concentra sus acciones en un solo menú.
class BusinessStoreProductCard extends StatelessWidget {
  const BusinessStoreProductCard({
    super.key,
    required this.product,
    required this.mediaHeight,
    required this.onTap,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final BusinessProduct product;
  final double mediaHeight;
  final ValueChanged<BusinessProduct> onTap, onEdit, onShare, onDelete;

  /// Coloca etiquetas fuera de la imagen para que el menú y el texto no se tapen.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final category = product.category?.trim() ?? '';
    final description = product.details.trim();
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NanoRadius.medium),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onTap(product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: mediaHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(NanoSpacing.xs),
                    child: Hero(
                      tag: 'store_product_${identityHashCode(product)}',
                      child: BusinessStoreMediaView(
                        mediaPath: (product.imagePath ?? '').trim().isNotEmpty
                            ? product.imagePath
                            : (product.mediaPaths.isNotEmpty
                                ? product.mediaPaths.first
                                : null),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: NanoSpacing.xs,
                    end: NanoSpacing.xs,
                    child: BusinessStoreProductMenu(
                      product: product,
                      onOpen: onTap,
                      onEdit: onEdit,
                      onShare: onShare,
                      onDelete: onDelete,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(NanoSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (category.isNotEmpty) ...[
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: NanoSpacing.xs),
                    ],
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: NanoSpacing.xs),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          height: 1.25,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const Spacer(),
                    // Escala el precio sin recortar dígitos en tarjetas estrechas.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        product.displayPriceLabel,
                        maxLines: 1,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15.5,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: NanoSpacing.xs),
                    BusinessStoreStockStatus(product: product),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
