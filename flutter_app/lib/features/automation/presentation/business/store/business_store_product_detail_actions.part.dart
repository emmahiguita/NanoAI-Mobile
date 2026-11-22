part of 'business_store_product_detail_sheet.dart';

/// Acciones existentes con áreas táctiles amplias. Al ampliar texto se apilan
/// para conservar sus etiquetas; compartir abre el flujo real del catálogo.
class _ProductDetailActions extends StatelessWidget {
  const _ProductDetailActions({required this.onEdit, required this.onShare});
  final VoidCallback onEdit, onShare;

  /// Apila botones cuando su etiqueta ampliada no cabe en dos columnas.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final edit = OutlinedButton.icon(
        onPressed: onEdit,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Editar ficha'),
      );
      final share = FilledButton.icon(
        onPressed: onShare,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, NanoSpacing.minTouch),
        ),
        icon: const Icon(Icons.ios_share_rounded, size: 16),
        label: const Text('Compartir'),
      );
      if (constraints.maxWidth < 140 + MediaQuery.textScalerOf(context).scale(14) * 10) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [share, const SizedBox(height: NanoSpacing.sm), edit],
        );
      }
      return Row(
        children: [
          Expanded(child: edit),
          const SizedBox(width: NanoSpacing.md),
          Expanded(child: share),
        ],
      );
    },
  );
}
