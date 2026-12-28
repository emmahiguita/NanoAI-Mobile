import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../engine/business/business_document_library.dart';
import '../../../engine/business/business_product.dart';
import '../../../engine/business/store_media_storage.dart';
import '../business_document_preview_viewer.dart';
import '../nano_business_new_order_dialog.dart';
import 'business_store_media_view.dart';
import 'business_store_stock_status.dart';

part 'business_store_product_detail_actions.part.dart';
part 'business_store_product_detail_widgets.part.dart';
part 'business_store_product_detail_body.part.dart';
part 'business_store_product_detail_contact.part.dart';
part 'business_store_product_detail_extras.part.dart';

enum _ProductDetailAction { sell, edit, share, delete }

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
    required ValueChanged<BusinessProduct> onDelete,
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
    if (action == _ProductDetailAction.sell) {
      final order = await NanoBusinessNewOrderDialog.show(
        context,
        initialProductId: product.id,
      );
      if (order != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pedido ${order.orderReference} creado (\$${order.totalAmount.toStringAsFixed(0)}).',
            ),
            action: SnackBarAction(
              label: 'Ver Pedidos',
              onPressed: () => GoRouter.maybeOf(context)?.push('/business?tab=2'),
            ),
          ),
        );
      }
      return;
    }
    if (action == _ProductDetailAction.edit) onEdit(product);
    if (action == _ProductDetailAction.share) onShare(product);
    if (action == _ProductDetailAction.delete) onDelete(product);
  }

  /// Mantiene las acciones accesibles sin consumir el alto en ventanas cortas.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final actions = _ProductDetailActions(
      onSell: product.isAvailable
          ? () => Navigator.pop(context, _ProductDetailAction.sell)
          : null,
      onEdit: () => Navigator.pop(context, _ProductDetailAction.edit),
      onShare: () => Navigator.pop(context, _ProductDetailAction.share),
      onDelete: () => Navigator.pop(context, _ProductDetailAction.delete),
    );
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(
          product.treatsAsService ? 'Ficha del servicio' : 'Ficha del producto',
        ),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final inlineActions = NanoBreakpoints.isShort(constraints.maxHeight);
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: NanoBreakpoints.mediumMax),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(NanoSpacing.lg),
                        children: [
                          _ProductDetailBody(product: product),
                          if (inlineActions) ...[
                            const SizedBox(height: NanoSpacing.xl),
                            actions,
                          ],
                        ],
                      ),
                    ),
                    if (!inlineActions) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NanoSpacing.lg,
                          vertical: NanoSpacing.md,
                        ),
                        child: actions,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
