// models_portrait_view.dart — Vista vertical de catálogo de modelos neurales.
// QUÉ HACE: Despliega la interfaz de modelos optimizada para orientación vertical en móviles.
// CÓMO FUNCIONA: Usa CustomScrollView con Slivers perezosos, sin banner animado continuo.
// POR QUÉ: Evita jank en scroll, protege el margen del Dock y cumple < 199 líneas.
library;

import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_motion_progress_expressions.dart';
import '../../../../core/widgets/navigation/nano_dock_geometry.dart'
    show nanoDockBottomReserve;
import '../../application/models_notifier.dart';
import '../../application/models_state.dart';
import 'model_screen_helpers.dart';
import 'model_storage_summary_card.dart';
import 'models_catalog_header.dart';
import 'models_category_grid.dart';
import 'models_category_header.dart';
import 'models_list_section.dart';
import 'models_recommended_strip.dart';
import 'models_search_and_filter.dart';
import 'models_top_nav_tabs.dart';

/// Vista vertical principal del módulo de Modelos con scroll perezoso por Slivers.
class ModelsPortraitView extends StatelessWidget {
  final ModelsState state;
  final ModelsNotifier notifier;
  final String chatModel;
  final TextEditingController searchController;
  final String activeFilter;
  final ModelsCatalogTab activeTab;
  final List<UnifiedModelItem> items;
  final double totalInstalledGb;
  final int totalInstalledCount, favoritesCount, downloadsCount;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<ModelsCatalogTab> onTabChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onPickDownloadDir;
  final VoidCallback? onOpenBenchmark, onRefreshCatalog;
  final ValueChanged<UnifiedModelItem> onShowDetails;

  const ModelsPortraitView({
    super.key,
    required this.state,
    required this.notifier,
    required this.chatModel,
    required this.searchController,
    required this.activeFilter,
    required this.activeTab,
    required this.items,
    required this.totalInstalledGb,
    required this.totalInstalledCount,
    this.favoritesCount = 0,
    this.downloadsCount = 0,
    required this.onFilterChanged,
    required this.onTabChanged,
    required this.onSearchChanged,
    required this.onPickDownloadDir,
    this.onOpenBenchmark,
    this.onRefreshCatalog,
    required this.onShowDetails,
  });

  /// Mantiene el mismo filtro contextual que escritorio sin alterar lista ni navegación móvil.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isExplorar = activeTab == ModelsCatalogTab.explorar;
    final isSearching = searchController.text.isNotEmpty;
    final isCategorySelected =
        isExplorar && activeFilter != 'Todos' && !isSearching;
    final isDefaultExplore =
        isExplorar && activeFilter == 'Todos' && !isSearching;
    final showFilters = isExplorar && !isCategorySelected;
    final showStorageCard =
        !isDefaultExplore &&
        !isCategorySelected &&
        (activeTab == ModelsCatalogTab.descargas ||
            activeTab == ModelsCatalogTab.instalados ||
            activeFilter == 'SD / Local');

    return NanoScrollProgressBar(
      child: CustomScrollView(
        slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: NanoSpacing.md,
            vertical: 2,
          ),
          sliver: SliverList.list(
            children: [
              if (Platform.isAndroid && !state.allFilesGranted)
                IosPermissionBanner(
                  onRequestAccess: () => notifier.requestAllFilesAccess(),
                ),
              ModelsCatalogHeader(
                onOpenBenchmark: onOpenBenchmark,
                onRefreshCatalog: onRefreshCatalog,
              ),
              ModelsTopNavTabs(
                activeTab: activeTab,
                onTabSelected: onTabChanged,
                installedCount: totalInstalledCount,
                favoritesCount: favoritesCount,
                downloadsCount: downloadsCount,
              ),
              const SizedBox(height: 10),
              ModelsSearchAndFilter(
                key: const ValueKey('models-search'),
                controller: searchController,
                activeFilter: activeFilter,
                onFilterChanged: onFilterChanged,
                onSearchChanged: onSearchChanged,
                // Mostramos los chips de familia tambien en Explorar para filtrar rapido.
                showFilters: showFilters,
                onClose: () => onFilterChanged('Todos'),
              ),
              const SizedBox(height: 8),
              if (isDefaultExplore) ...[
                ModelsRecommendedStrip(
                  items: items,
                  chatModel: chatModel,
                  notifier: notifier,
                  onShowDetails: onShowDetails,
                ),
                ModelsCategoryGrid(
                  items: items,
                  onCategorySelected: onFilterChanged,
                ),
              ],
              if (isCategorySelected) ...[
                ModelsCategoryHeader(
                  title: Platform.isIOS && activeFilter == 'SD / Local'
                      ? 'Archivos / Local'
                      : activeFilter,
                  count: items.length,
                  onBack: () => onFilterChanged('Todos'),
                ),
                const SizedBox(height: 8),
              ],
              if (showStorageCard) ...[
                ModelStorageSummaryCard(
                  totalInstalledGb: totalInstalledGb,
                  totalInstalledCount: totalInstalledCount,
                  isScanning: state.scanning,
                  downloadDir: state.downloadDir,
                  onScan: () => notifier.scanStorageAll(),
                  onPickDownloadDir: onPickDownloadDir,
                  onImportFromSd: () => notifier.pickCustomModelFile(),
                ),
                const SizedBox(height: 8),
              ],
              if (!isDefaultExplore && state.scanError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    state.scanError!,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!isDefaultExplore)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: NanoSpacing.md),
            sliver: ModelsListSection.buildSliver(
              items: items,
              chatModel: chatModel,
              activeFilter: activeFilter,
              showGroupCounts:
                  activeTab != ModelsCatalogTab.instalados,
              loadingDetectedUri: state.loadingDetectedUri,
              notifier: notifier,
              onShowDetails: onShowDetails,
            ),
          ),
        // Reserva geométrica real (insets + dock) para que la última fila nunca quede tapada.
        SliverToBoxAdapter(
          child: SizedBox(height: nanoDockBottomReserve(context)),
        ),
      ],
      ),
    );
  }
}
