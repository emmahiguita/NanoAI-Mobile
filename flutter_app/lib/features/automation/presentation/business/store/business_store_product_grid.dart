import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import '../../../engine/business/business_product.dart';
import 'business_store_product_card.dart';

/// Calcula columnas con el ancho real y la escala de texto del teléfono.
/// Reserva dos líneas para nombre y disponibilidad, evitando alturas por intuición.
class BusinessStoreProductGrid extends StatelessWidget {
  const BusinessStoreProductGrid({
    super.key,
    required this.products,
    required this.onTap,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });
  final List<BusinessProduct> products;
  final ValueChanged<BusinessProduct> onTap, onEdit, onShare, onDelete;

  /// Usa las mismas alturas que la tarjeta, incluso con texto ampliado.
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context);
      const gutter = NanoSpacing.md;
      final width = math.max(1.0, constraints.crossAxisExtent - 2 * NanoSpacing.lg);
      final minimum = 152 * math.max(1.0, scale.scale(14) / 14);
      final columns = ((width + gutter) / (minimum + gutter))
          .floor()
          .clamp(1, 4);
      final cardWidth = (width - gutter * (columns - 1)) / columns;
      final mediaHeight = (cardWidth * .75).clamp(110.0, 240.0);
      final descriptionHeight = products.any((p) => p.details.trim().isNotEmpty)
          ? scale.scale(12) * 1.3 * 2 + NanoSpacing.xs
          : 0.0;
      final textHeight =
          descriptionHeight +
          scale.scale(11) * 1.3 +
          scale.scale(14) * 1.3 * 2 +
          scale.scale(16) * 1.25 +
          scale.scale(11) * 1.3 * 2;
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          NanoSpacing.lg, NanoSpacing.xs, NanoSpacing.lg, NanoSpacing.xs,
        ),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns.toInt(),
            mainAxisExtent: mediaHeight + textHeight + NanoSpacing.xxxl,
            crossAxisSpacing: gutter,
            mainAxisSpacing: gutter,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => BusinessStoreProductCard(
              key: ValueKey(products[index].id),
              product: products[index],
              mediaHeight: mediaHeight,
              onTap: onTap,
              onEdit: onEdit,
              onShare: onShare,
              onDelete: onDelete,
            ),
            childCount: products.length,
          ),
        ),
      );
    },
  );
}
