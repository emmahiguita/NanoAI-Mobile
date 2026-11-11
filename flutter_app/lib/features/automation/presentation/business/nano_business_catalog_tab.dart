/// Administra productos reales, stock, edición y exportación PDF.
/// Observa [businessFactsNotifierProvider] para que cada cambio llegue al agente.
/// En horizontal compacta las acciones sin duplicar la lógica del catálogo.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import '../../engine/business/business_facts.dart';
import '../../engine/business/business_facts_providers.dart';
import '../automation_visual_theme.dart';
import '../connectors/business_connectors_sheet.dart';
import '../promotions/nano_promo_composer_dialog.dart';
import 'catalog_pdf_preview_dialog.dart';
import 'business_document_library_dialog.dart';
import 'business_library_section_tabs.dart';
import '../widgets/dialogs/product_dialog.dart';
import '../widgets/settings_tile_components.dart';
import '../../../../core/widgets/nano_promo_card.dart';

part 'nano_business_catalog_actions.part.dart';

class NanoBusinessCatalogTab extends ConsumerWidget {
  const NanoBusinessCatalogTab({super.key});

  @override
  /// Conserva datos y acciones; el scope comun reserva el espacio de navegacion.
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = AutomationVisual.of(context);
    final facts = ref.watch(businessFactsNotifierProvider);
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve),
      children: [
        if (isLandscape && facts.products.isNotEmpty)
          Row(
            children: [
              Expanded(child: _buildAddButton(context, visual, notifier)),
              const SizedBox(width: 8),
              Expanded(child: _buildConnectButton(context, visual)),
              const SizedBox(width: 8),
              Expanded(child: _buildPdfButton(context, facts)),
            ],
          )
        else ...[
          Row(
            children: [
              Expanded(child: _buildAddButton(context, visual, notifier)),
              const SizedBox(width: 8),
              Expanded(child: _buildConnectButton(context, visual)),
            ],
          ),
          if (facts.products.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildPdfButton(context, facts),
          ],
        ],
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => BusinessDocumentLibraryDialog.show(
            context,
            facts,
            initialSection: BusinessLibrarySection.store,
          ),
          icon: const Icon(Icons.storefront_outlined, size: 18),
          label: const Text('Abrir tienda'),
        ),
        OutlinedButton.icon(
          onPressed: () => BusinessDocumentLibraryDialog.show(context, facts),
          icon: const Icon(Icons.folder_open_rounded, size: 16),
          label: const Text('Documentos para compartir'),
        ),
        const SizedBox(height: 14),
        if (facts.products.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: isLandscape ? 16 : 36),
            child: Column(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 40,
                  color: visual.textMuted.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sin productos en el catálogo',
                  style: TextStyle(
                    color: visual.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Agrega tus productos para que Nano responda precios y stock.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: visual.textMuted, fontSize: 12),
                ),
              ],
            ),
          )
        else
          SettingsCard(
            children: facts.products.map((p) {
              final stockLabel = p.stock != null
                  ? (p.stock! > 0 ? '${p.stock} en stock' : 'Agotado')
                  : 'Stock flexible';
              final detailLabel = p.details.trim().isNotEmpty
                  ? ' · ${p.details.trim()}'
                  : '';
              final categoryLabel =
                  p.category != null && p.category!.trim().isNotEmpty
                  ? ' [${p.category!.trim()}]'
                  : '';
              final skuLabel = p.sku != null && p.sku!.trim().isNotEmpty
                  ? ' · SKU: ${p.sku!.trim()}'
                  : '';
              final statusPrefix = !p.isAvailable ? '⛔ (Pausado) ' : '';

              return SettingsRow(
                icon: p.isAvailable
                    ? Icons.sell_outlined
                    : Icons.pause_circle_outline_rounded,
                title: '$statusPrefix${p.name}$categoryLabel',
                subtitle: '${p.priceLabel} · $stockLabel$skuLabel$detailLabel',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.campaign_outlined, size: 19),
                      tooltip: 'Promocionar con imagen en notificación',
                      onPressed: () => NanoPromoComposerDialog.show(
                        context,
                        initialTitle: 'Oferta: ${p.name}',
                        initialBenefit: '${p.priceLabel} · $stockLabel',
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: visual.textMuted,
                      onPressed: () => notifier.removeProduct(p.id),
                    ),
                  ],
                ),
                showChevron: false,
                onTap: () => _editCatalogProduct(context, notifier, p),
              );
            }).toList(),
          ),
        const SizedBox(height: 12),
        NanoPromoCard(
          title: 'Conexión Continua & Cobros Digitales',
          description:
              'Vincula tu catálogo con hojas en la nube (Excel/Sheets) o añade pasarelas de pago para cobrar directo en WhatsApp.',
          badgeText: 'IMPULSA TU NEGOCIO',
          icon: Icons.trending_up_rounded,
          actionLabel: 'Explorar conectores',
          onActionTap: () => BusinessConnectorsSheet.show(context),
        ),
      ],
    );
  }
}
