import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import '../../../engine/business/business_product.dart';
import 'business_store_media_view.dart';
import 'business_store_stock_status.dart';

part 'business_store_product_detail_actions.part.dart';
part 'business_store_product_detail_widgets.part.dart';
part 'business_store_product_detail_body.part.dart';

enum _ProductDetailAction { edit, share }

/// Página de producto con lectura desplazable y acceso fijo a editar y compartir.
class BusinessStoreProductDetailSheet extends StatelessWidget {
  const BusinessStoreProductDetailSheet({super.key, required this.product});
  final BusinessProduct product;

  /// Ejecuta la acción elegida después de cerrar únicamente la ficha.
  static Future<void> show(
    BuildContext context, {
    required BusinessProduct product,
    required ValueChanged<BusinessProduct> onEdit,
    required ValueChanged<BusinessProduct> onShare,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final action = await navigator.push<_ProductDetailAction>(
      MaterialPageRoute(
        builder: (_) =>
            themes.wrap(BusinessStoreProductDetailSheet(product: product)),
      ),
    );
    if (!context.mounted) return;
    if (action == _ProductDetailAction.edit) onEdit(product);
    if (action == _ProductDetailAction.share) onShare(product);
  }

  /// Usa la superficie de página de Nano y centra la ficha en pantallas amplias.
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detalle del producto')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: NanoBreakpoints.mediumMax,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _ProductDetailBody(product: product),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: _ProductDetailActions(
                  onEdit: () =>
                      Navigator.pop(context, _ProductDetailAction.edit),
                  onShare: () =>
                      Navigator.pop(context, _ProductDetailAction.share),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
