// business_store_product_detail_actions.part.dart
//
// QUÉ HACE:
// Renderiza las acciones principales de la ficha de producto en Nano Tienda:
// Vender (crear pedido), Compartir, Editar y Eliminar.
//
// CÓMO FUNCIONA:
// Adapta la disposición a pantallas estrechas o texto ampliado conservando áreas táctiles >= 48dp.
//
// POR QUÉ EXISTE:
// Conecta la vitrina visual de la Tienda directamente con el flujo real de Pedidos y Caja (< 95L).

part of 'business_store_product_detail_sheet.dart';

class _ProductDetailActions extends StatelessWidget {
  const _ProductDetailActions({
    required this.onSell,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });
  final VoidCallback? onSell;
  final VoidCallback onEdit, onShare, onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final colors = Theme.of(context).colorScheme;
      final sell = FilledButton.icon(
        onPressed: onSell,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
        label: const Text('Vender'),
      );
      final edit = OutlinedButton.icon(
        onPressed: onEdit,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Editar'),
      );
      final share = FilledButton.tonalIcon(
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
      if (constraints.maxWidth < 260 + MediaQuery.textScalerOf(context).scale(14) * 10) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sell,
            const SizedBox(height: NanoSpacing.sm),
            Row(
              children: [
                delete,
                const SizedBox(width: NanoSpacing.xs),
                Expanded(child: edit),
                const SizedBox(width: NanoSpacing.sm),
                Expanded(child: share),
              ],
            ),
          ],
        );
      }
      return Row(
        children: [
          delete,
          const SizedBox(width: NanoSpacing.xs),
          Expanded(child: edit),
          const SizedBox(width: NanoSpacing.sm),
          Expanded(child: share),
          const SizedBox(width: NanoSpacing.sm),
          Expanded(child: sell),
        ],
      );
    },
  );
}
