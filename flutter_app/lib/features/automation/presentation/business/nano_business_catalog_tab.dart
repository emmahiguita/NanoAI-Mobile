import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts.dart';
import '../../engine/business/business_facts_providers.dart';
import '../connectors/business_connectors_sheet.dart';
import '../promotions/nano_promo_composer_dialog.dart';
import '../widgets/dialogs/product_dialog.dart';
import '../widgets/nano_corner_menu.dart';
import '../widgets/settings_row.dart';
import 'business_document_library_dialog.dart';
import 'business_library_section_tabs.dart';
import 'catalog_pdf_preview_dialog.dart';
import 'nano_business_sections.dart';

part 'nano_business_catalog_actions.part.dart';

/// Catálogo comercial compartido con el agente, la tienda y la biblioteca.
class NanoBusinessCatalogTab extends ConsumerWidget {
  const NanoBusinessCatalogTab({super.key});

  /// Prioriza la creación y presenta el inventario en filas con iconografía limpia sin fondo.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = ref.watch(businessFactsNotifierProvider);
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    return NanoBusinessList(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _editCatalogProduct(context, notifier),
                icon: const Icon(CupertinoIcons.add, size: 17),
                label: const Text('Añadir'),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => BusinessDocumentLibraryDialog.show(
                          context,
                          facts,
                          initialSection: BusinessLibrarySection.store,
                        ),
                        icon: const Icon(CupertinoIcons.bag, size: 17),
                        label: const Text('Tienda'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            BusinessDocumentLibraryDialog.show(context, facts),
                        icon: const Icon(CupertinoIcons.folder, size: 17),
                        label: const Text('Biblioteca'),
                      ),
                    ],
                  ),
                ),
              ),
              MenuAnchor(
                builder: (context, controller, child) => IconButton(
                  tooltip: 'Más opciones del catálogo',
                  icon: const Icon(CupertinoIcons.ellipsis, size: 19),
                  onPressed: () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                ),
                menuChildren: [
                  MenuItemButton(
                    leadingIcon: const Icon(CupertinoIcons.link, size: 17),
                    onPressed: () => BusinessConnectorsSheet.show(context),
                    child: const Text('Conectar datos'),
                  ),
                  if (facts.products.isNotEmpty)
                    MenuItemButton(
                      leadingIcon: const Icon(
                        CupertinoIcons.doc_text,
                        size: 17,
                      ),
                      onPressed: () =>
                          CatalogPdfPreviewDialog.show(context, facts),
                      child: const Text('Exportar PDF'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, indent: 12, endIndent: 12),
        NanoBusinessSection(
          'Productos y servicios',
          children: [
            if (facts.products.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Añade una ficha para que Nano pueda informar precios, disponibilidad y detalles.',
                ),
              ),
            for (final product in facts.products)
              _productRow(context, notifier, product),
          ],
        ),
      ],
    );
  }

  /// Muestra la disponibilidad en una ficha con acciones en la esquina superior.
  Widget _productRow(
    BuildContext context,
    BusinessFactsNotifier notifier,
    BusinessProduct product,
  ) {
    final stock = switch (product.stock) {
      _ when !product.isAvailable => 'Pausado',
      0 => 'Agotado',
      final count? => 'Existencias: $count',
      null => 'Disponible',
    };
    return SettingsRow(
      key: ValueKey(product.id),
      icon: product.isAvailable
          ? CupertinoIcons.tag
          : CupertinoIcons.pause_circle,
      title: product.name,
      subtitle: [
        product.priceLabel,
        stock,
        if (product.category?.trim().isNotEmpty == true)
          product.category!.trim(),
      ].join(' · '),
      onTap: () => _editCatalogProduct(context, notifier, product),
      cornerMenu: NanoCornerMenu<_ProductAction>(
        tooltip: 'Acciones de ${product.name}',
        onSelected: (action) {
          switch (action) {
            case _ProductAction.promote:
              NanoPromoComposerDialog.show(
                context,
                initialTitle: product.name,
                initialBenefit: '${product.priceLabel} · $stock',
              );
            case _ProductAction.remove:
              _removeCatalogProduct(context, notifier, product);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _ProductAction.promote,
            child: Text('Crear promoción'),
          ),
          PopupMenuItem(
            value: _ProductAction.remove,
            child: Text('Eliminar ficha'),
          ),
        ],
      ),
    );
  }
}

enum _ProductAction { promote, remove }
