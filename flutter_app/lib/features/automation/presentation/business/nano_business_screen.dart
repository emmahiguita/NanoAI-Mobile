import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/nano_breakpoint.dart';
import '../../../../core/widgets/nano_viewport_column.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../../core/widgets/navigation/nano_navigation_panel.dart';
import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import '../automation_visual_theme.dart';
import '../widgets/nano_agent_tabs.dart';
import 'nano_business_catalog_tab.dart';
import 'nano_business_channels_tab.dart';
import 'nano_business_header.dart';
import 'nano_business_info_tab.dart';
import 'nano_business_orders_tab.dart';
import 'nano_business_service_tab.dart';

/// Pantalla de gestión comercial con una navegación compartida en todos los tamaños.
class NanoBusinessScreen extends ConsumerStatefulWidget {
  const NanoBusinessScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<NanoBusinessScreen> createState() => _NanoBusinessScreenState();
}

class _NanoBusinessScreenState extends ConsumerState<NanoBusinessScreen> {
  static const _labels = [
    'Negocio',
    'Catálogo',
    'Pedidos',
    'Atención',
    'Canales',
  ];
  static const _views = [
    NanoBusinessInfoTab(),
    NanoBusinessCatalogTab(),
    NanoBusinessOrdersTab(),
    NanoBusinessServiceTab(),
    NanoBusinessChannelsTab(),
  ];
  late Future<void> _ready;

  /// Espera la lectura local antes de que una edición use valores iniciales vacíos.
  @override
  void initState() {
    super.initState();
    CommercialOrderStore.ensureLoaded();
    _ready = ref.read(businessFactsNotifierProvider.notifier).requireReady();
  }

  /// Recupera el registro cuando la carga inicial falló.
  void _retry() {
    final notifier = ref.read(businessFactsNotifierProvider.notifier);
    setState(
      () => _ready = notifier.reload().then((_) => notifier.requireReady()),
    );
  }

  /// Mantiene el mismo TabController al cambiar ancho, orientación o escala.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final name = ref.watch(
      businessFactsNotifierProvider.select((facts) => facts.businessName),
    );
    return Theme(
      data: AutomationVisual.theme(context),
      child: DefaultTabController(
        length: _labels.length,
        initialIndex: widget.initialTabIndex.clamp(0, _labels.length - 1),
        child: Scaffold(
          backgroundColor: visual.canvas,
          body: Stack(
            children: [
              const Positioned.fill(child: AutomationBackdrop()),
              NanoShellBarScope(
                slotId: 'nano_business',
                child: SafeArea(
                  bottom: false,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(16) / 16;
                      final inline =
                          bounds.maxWidth >= NanoBreakpoints.mediumMax * scale;
                      final identity = NanoBusinessHeader(businessName: name);
                      const tabs = NanoAgentTabs(labels: _labels);
                      return NanoViewportColumn(
                        header: NanoDrawerHeader(
                          child: inline
                              ? Row(
                                  children: [
                                    Expanded(child: identity),
                                    const Expanded(flex: 2, child: tabs),
                                  ],
                                )
                              : Column(children: [identity, tabs]),
                        ),
                        body: FutureBuilder<void>(
                          future: _ready,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            if (snapshot.hasError) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: _retry,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text(
                                    'No se pudo cargar el negocio. Reintentar',
                                  ),
                                ),
                              );
                            }
                            return const TabBarView(children: _views);
                          },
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
