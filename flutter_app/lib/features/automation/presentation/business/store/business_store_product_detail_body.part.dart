part of 'business_store_product_detail_sheet.dart';

/// Fotografía completa y datos con jerarquía editorial. En ventanas anchas usa
/// dos columnas; en móvil apila todo y mantiene el desplazamiento natural.
class _ProductDetailBody extends StatelessWidget {
  const _ProductDetailBody({required this.product});
  final BusinessProduct product;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final primaryMedia = (product.imagePath ?? '').trim().isNotEmpty
          ? product.imagePath!.trim()
          : (product.mediaPaths.isNotEmpty ? product.mediaPaths.first.trim() : null);
      final isVideo = isStoreVideoMedia(primaryMedia);
      final mediaPreview = Hero(
        tag: 'store_product_${identityHashCode(product)}',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(16),
          ),
          child: BusinessStoreMediaView(
            mediaPath: primaryMedia,
            height: (MediaQuery.sizeOf(context).height * .3).clamp(160.0, 280.0),
            fit: BoxFit.contain,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
      final media = isVideo && (primaryMedia?.isNotEmpty ?? false)
          ? InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => StoreMediaStorage.openMediaFile(primaryMedia!),
              child: mediaPreview,
            )
          : mediaPreview;
      final information = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProductDetailHeader(product: product),
          const SizedBox(height: 12),
          _ProductDetailStockRow(product: product),
          if (product.contact?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: 16),
            _ProductDetailContactCard(contact: product.contact!),
          ],
          if (product.mediaPaths.isNotEmpty) ...[
            const SizedBox(height: 20),
            _ProductDetailMediaGallery(paths: product.mediaPaths),
          ],
          if (product.details.trim().isNotEmpty) ...[
            const SizedBox(height: 24),
            _ProductDetailDescription(details: product.details),
          ],
          if (product.variants.isNotEmpty) ...[
            const SizedBox(height: 24),
            _ProductDetailVariants(
              variants: product.variants,
              isBaseQuote: product.isBaseQuotePrice,
            ),
          ],
          if (product.attachmentPaths.isNotEmpty) ...[
            const SizedBox(height: 24),
            _ProductDetailAttachments(paths: product.attachmentPaths),
          ],
        ],
      );
      if (constraints.maxWidth >= 540 && MediaQuery.textScalerOf(context).scale(14) < 20) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: media),
            const SizedBox(width: 24),
            Expanded(child: information),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [media, const SizedBox(height: 20), information],
      );
    },
  );
}
