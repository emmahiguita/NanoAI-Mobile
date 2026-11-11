/// NANO-BUSINESS-SCREEN — Pantalla unificada y estudio completo de Nano Negocio.
///
/// QUÉ HACE:
/// Integra en una sola experiencia comercial la gestión total de ventas:
/// catálogo de productos/servicios, medios de pago, logística/atención y canales.
///
/// CÓMO FUNCIONA:
/// - Mide el ancho disponible y adapta la cabecera al contenido.
/// - En modo vertical (portrait), despliega un encabezado completo con badges y pestañas amplias.
/// - En modo horizontal (landscape), activa [NanoBusinessLandscapeBar], compactando la cabecera
///   a 50px para maximizar el área de trabajo y eliminar cuellos de botella y desbordamientos.
/// - Permite activar o desactivar Nano Negocio directamente vía [RuleRegistry], persistiendo en SQLite.
///
/// POR QUÉ:
/// Cumple con los lineamientos de arquitectura limpia, SOLID, Material Expressive y código < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../widgets/nano_agent_tabs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/navigation/nano_navigation_panel.dart';
import '../../application/automation_coordinator_provider.dart'
    show ruleRegistryProvider;
import '../../engine/business/business_facts_providers.dart';
import '../../engine/messaging/messaging_package.dart';
import '../automation_visual_theme.dart';
import 'nano_business_catalog_tab.dart';
import 'nano_business_channels_tab.dart';
import 'nano_business_header.dart';
import 'nano_business_info_tab.dart';
import 'nano_business_landscape_bar.dart';
import 'nano_business_payments_tab.dart';
import 'nano_business_service_tab.dart';

class NanoBusinessScreen extends ConsumerWidget {
  final int initialTabIndex;

  const NanoBusinessScreen({super.key, this.initialTabIndex = 0});

  @override
  /// Conserva reglas y pestanas del perfil con reserva y presentacion compartidas.
  Widget build(BuildContext context, WidgetRef ref) {
    final visual = AutomationVisual.of(context);
    final ruleRegistry = ref.watch(ruleRegistryProvider);
    final facts = ref.watch(businessFactsNotifierProvider);

    final isW4bActive = ruleRegistry.isWhatsAppRuleActive(
      MessagingPackage.whatsappBusiness,
    );
    final businessName = facts.businessName.trim().isEmpty
        ? 'Nano Negocio'
        : facts.businessName.trim();

    // Canales y capacidades activas reales calculadas dinámicamente sin simulación
    final activeChannels = <String>[
      if (isW4bActive) 'WhatsApp Business',
      if (facts.products.isNotEmpty) '${facts.products.length} productos',
      if (facts.delivery.trim().isNotEmpty) 'Envíos',
      if (facts.payments.trim().isNotEmpty) 'Pagos',
    ];

    void toggleBusinessActive(bool active) {
      if (active) {
        ref
            .read(ruleRegistryProvider)
            .seedWhatsAppRule(MessagingPackage.whatsappBusiness);
      } else {
        ref
            .read(ruleRegistryProvider)
            .removeWhatsAppRule(MessagingPackage.whatsappBusiness);
      }
    }

    // Envuelve el estudio comercial con el tema y lienzo (AutomationBackdrop)
    // de AutomationVisual para garantizar contraste WCAG en Tema Claro y Oscuro.
    return Theme(
      data: AutomationVisual.theme(context),
      child: DefaultTabController(
        length: 5,
        initialIndex: initialTabIndex.clamp(0, 4),
        child: Scaffold(
          backgroundColor: visual.canvas,
          body: Stack(
            children: [
              const Positioned.fill(child: AutomationBackdrop()),
              NanoShellBarScope(
                slotId: 'nano_business',
                child: SafeArea(
                  top: true,
                  bottom: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(16) / 16;
                      final inline =
                          constraints.maxWidth >=
                          NanoBreakpoints.compactMax * scale;
                      return NanoViewportColumn(
                        header: Column(
                          children: [
                            if (inline)
                              NanoDrawerHeader(
                                child: NanoBusinessLandscapeBar(
                                  businessName: businessName,
                                  isActive: isW4bActive,
                                  onToggleActive: toggleBusinessActive,
                                ),
                              )
                            else ...[
                              const NanoDrawerHeader(
                                child: AutomationBackHeader(),
                              ),
                              NanoBusinessHeader(
                                businessName: businessName,
                                isActive: isW4bActive,
                                activeChannels: activeChannels,
                                onToggleActive: toggleBusinessActive,
                              ),
                              const NanoAgentTabs(
                                labels: [
                                  'Negocio',
                                  'Productos',
                                  'Pagos',
                                  'Atención',
                                  'Canales',
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                          ],
                        ),
                        body: const TabBarView(
                          children: [
                            NanoBusinessInfoTab(),
                            NanoBusinessCatalogTab(),
                            NanoBusinessPaymentsTab(),
                            NanoBusinessServiceTab(),
                            NanoBusinessChannelsTab(),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
