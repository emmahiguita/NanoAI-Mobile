// models_landscape_view.dart — Vista horizontal adaptativa de modelos neurales.
// QUÉ HACE: Organiza la pantalla en 2 columnas (panel de control + catálogo perezoso) en modo apaisado.
// CÓMO FUNCIONA: Usa CustomScrollView con Slivers en el panel derecho para no instanciar tarjetas ocultas.
// POR QUÉ: Permite navegación ergonómica en pantallas apaisadas sin jank ni solapamiento (< 199 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserveLandscape;
import '../../application/models_notifier.dart';
import '../../application/models_state.dart';
import 'model_screen_helpers.dart';
import 'model_storage_summary_card.dart';
import 'models_catalog_header.dart';
import 'models_category_grid.dart';
import 'models_category_header.dart';
import 'models_list_section.dart';
import 'models_search_and_filter.dart';
import 'models_top_nav_tabs.dart';

/// Vista horizontal de dos columnas para el módulo de Modelos.
class ModelsLandscapeView extends StatelessWidget {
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
  final ValueChanged<String> onSelectRecommendedModel;

  const ModelsLandscapeView({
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
    required this.onSelectRecommendedModel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isExplorar = activeTab == ModelsCatalogTab.explorar;
    final isSearching = searchController.text.isNotEmpty;
    final isCategorySelected =
        isExplorar && activeFilter != 'Todos' && !isSearching;
    final isDefaultExplore =
        isExplorar && activeFilter == 'Todos' && !isSearching;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: NanoSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: ListView(
              padding: const EdgeInsets.only(
                right: 6,
                bottom: kNanoBarScrollReserveLandscape,
              ),
              children: [
                if (!state.allFilesGranted)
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
                const SizedBox(height: 6),
                ModelsSearchAndFilter(
                  controller: searchController,
                  activeFilter: activeFilter,
                  onFilterChanged: onFilterChanged,
                  onSearchChanged: onSearchChanged,
                  isCompact: true,
                  showFilters: !isDefaultExplore && !isCategorySelected,
                  onClose: () => onFilterChanged('Todos'),
                ),
                const SizedBox(height: 6),
                if (activeTab == ModelsCatalogTab.descargas ||
                    activeTab == ModelsCatalogTab.instalados ||
                    activeFilter == 'SD / Local') ...[
                  ModelStorageSummaryCard(
                    totalInstalledGb: totalInstalledGb,
                    totalInstalledCount: totalInstalledCount,
                    isScanning: state.scanning,
                    downloadDir: state.downloadDir,
                    onScan: () => notifier.scanStorageAll(),
                    onPickDownloadDir: onPickDownloadDir,
                    onImportFromSd: () => notifier.pickCustomModelFile(),
                  ),
                  const SizedBox(height: 6),
                ],
                if (state.scanError != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    state.scanError!,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10.5,
                      color: colors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          VerticalDivider(
            width: 1,
            thickness: 1,
            color: colors.outlineVariant.withValues(alpha: 0.15),
          ),
          Expanded(
            flex: 6,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.only(left: 6),
                  sliver: isDefaultExplore
                      ? SliverToBoxAdapter(
                          child: ModelsCategoryGrid(
                            items: items,
                            onCategorySelected: onFilterChanged,
                          ),
                        )
                      : SliverMainAxisGroup(
                          slivers: [
                            if (isCategorySelected)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: ModelsCategoryHeader(
                                    title: activeFilter,
                                    count: items.length,
                                    onBack: () => onFilterChanged('Todos'),
                                  ),
                                ),
                              ),
                            ModelsListSection.buildSliver(
                              items: items,
                              chatModel: chatModel,
                              activeFilter: activeFilter,
                              loadingDetectedUri: state.loadingDetectedUri,
                              notifier: notifier,
                              onShowDetails: onShowDetails,
                            ),
                          ],
                        ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: kNanoBarScrollReserveLandscape),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
