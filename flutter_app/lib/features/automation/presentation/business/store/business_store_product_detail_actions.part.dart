part of 'business_store_product_detail_sheet.dart';

/// Acciones existentes con áreas táctiles amplias. Al ampliar texto se apilan
/// para conservar sus etiquetas; compartir abre el flujo real del catálogo.
class _ProductDetailActions extends StatelessWidget {
  const _ProductDetailActions({
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });
  final VoidCallback onEdit, onShare, onDelete;

  /// Muestra editar, compartir y un botón destructivo para eliminar el producto.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final colors = Theme.of(context).colorScheme;
      final edit = OutlinedButton.icon(
        onPressed: onEdit,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Editar'),
      );
      final share = FilledButton.icon(
        onPressed: onShare,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.ios_share_rounded, size: 16),
        label: const Text('Compartir'),
      );
      final delete = IconButton(
        onPressed: onDelete,
        tooltip: 'Eliminar producto',
        style: IconButton.styleFrom(
          foregroundColor: colors.error,
          minimumSize: const Size(NanoSpacing.minTouch, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.delete_outline_rounded),
      );
      if (constraints.maxWidth < 160 + MediaQuery.textScalerOf(context).scale(14) * 10) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            share,
            const SizedBox(height: NanoSpacing.sm),
            edit,
            const SizedBox(height: NanoSpacing.sm),
            Align(alignment: Alignment.centerLeft, child: delete),
          ],
        );
      }
      return Row(
        children: [
          delete,
          const SizedBox(width: NanoSpacing.sm),
          Expanded(child: edit),
          const SizedBox(width: NanoSpacing.md),
          Expanded(child: share),
        ],
      );
    },
  );
}
