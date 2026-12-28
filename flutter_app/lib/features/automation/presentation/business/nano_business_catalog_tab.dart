// nano_business_catalog_tab.dart
//
// QUÉ HACE:
// Muestra y gestiona el catálogo de productos y servicios del negocio en Nano Negocios.
//
// CÓMO FUNCIONA:
// Lista las fichas desde `businessFactsNotifierProvider`, ofrece creación rápida,
// acceso unificado a la tienda/archivos y menú de conectores y exportación PDF.
//
// POR QUÉ EXISTE:
// Centraliza la administración del inventario con controles simples y sin accesos duplicados.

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
import 'nano_business_catalog_search_bar.dart';
import 'nano_business_sections.dart';

part 'nano_business_catalog_actions.part.dart';

/// Catálogo comercial compartido con el agente, la tienda y la biblioteca.
class NanoBusinessCatalogTab extends ConsumerStatefulWidget {
  const NanoBusinessCatalogTab({super.key});

  @override
  ConsumerState<NanoBusinessCatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends ConsumerState<NanoBusinessCatalogTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  CatalogStockFilter _filter = CatalogStockFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Prioriza la creación, búsqueda instantánea y filtros de disponibilidad.
  @override
  Widget build(BuildContext context) {
    final facts = ref.watch(businessFactsNotifierProvider);
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    final filtered = filterBusinessCatalogProducts(
      facts.products,
      _query,
      _filter,
    );
    return NanoBusinessList(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                ),
                onPressed: () => _editCatalogProduct(context, notifier),
                icon: const Icon(CupertinoIcons.add, size: 17),
                label: const Text(
                  'Añadir',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                  onPressed: () => BusinessDocumentLibraryDialog.show(
                    context,
                    facts,
                    initialSection: BusinessLibrarySection.store,
                  ),
                  icon: const Icon(CupertinoIcons.bag, size: 16),
                  label: const Text(
                    'Tienda y archivos',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 4),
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
        if (facts.products.isNotEmpty)
          NanoBusinessCatalogSearchBar(
            controller: _searchCtrl,
            query: _query,
            filter: _filter,
            onQueryChanged: (v) => setState(() => _query = v),
            onFilterChanged: (f) => setState(() => _filter = f),
          ),
        NanoBusinessSection(
          'Productos y servicios (${filtered.length})',
          children: [
            if (facts.products.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Añade una ficha para que Nano pueda informar precios, disponibilidad y detalles.',
                ),
              )
            else if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Ningún producto coincide con tu búsqueda o filtro.'),
              ),
            for (final product in filtered)
              _productRow(context, notifier, product),
          ],
        ),
      ],
    );
  }
}

enum _ProductAction { promote, remove }
