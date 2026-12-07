// business_store_product_menu.dart
//
// QUÉ HACE:
// Menú de opciones compacto y discreto (3 puntos) para cada producto del catálogo.
//
// CÓMO FUNCIONA:
// - Botón de 30×30 dp con icono sutil de elipsis y esquinas redondeadas.
// - Despliega menú flotante: Ver producto, Editar y Compartir.
//
// POR QUÉ:
// Elimina el botón circular invasivo y optimiza la jerarquía visual (< 65 líneas).

import 'package:flutter/material.dart';
import '../../../engine/business/business_product.dart';
import '../business_library_action_menu.dart';

/// Botón de menú contextual por producto con área táctil accesible (44×44 dp)
/// y contraste garantizado sobre fotografías claras u oscuras.
class BusinessStoreProductMenu extends StatelessWidget {
  const BusinessStoreProductMenu({
    super.key,
    required this.product,
    required this.onOpen,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final BusinessProduct product;
  final ValueChanged<BusinessProduct> onOpen, onEdit, onShare, onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Opciones de ${product.name}',
      child: Builder(
        builder: (btnContext) => InkWell(
          onTap: () => _show(btnContext),
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.outlineVariant, width: 0.75),
                ),
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _show(BuildContext context) async {
    final action = await showBusinessLibraryMenu(
      context,
      title: product.name,
      options: const [
        BusinessLibraryOption('open', 'Ver ficha', icon: Icons.visibility_outlined),
        BusinessLibraryOption('edit', 'Editar ficha', icon: Icons.edit_outlined),
        BusinessLibraryOption('share', 'Compartir', icon: Icons.ios_share_rounded),
        BusinessLibraryOption(
          'delete',
          'Eliminar',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case 'open':
        onOpen(product);
      case 'edit':
        onEdit(product);
      case 'share':
        onShare(product);
      case 'delete':
        onDelete(product);
    }
  }
}
