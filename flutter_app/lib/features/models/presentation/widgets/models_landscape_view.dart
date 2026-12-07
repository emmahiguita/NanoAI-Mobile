// models_landscape_view.dart — Vista horizontal adaptativa de modelos neurales.
// QUÉ HACE: Organiza la pantalla en 2 columnas (panel de control + catálogo perezoso) en modo apaisado.
// CÓMO FUNCIONA: Usa CustomScrollView con Slivers en el panel derecho para no instanciar tarjetas ocultas.
// POR QUÉ: Permite navegación ergonómica en pantallas apaisadas sin jank ni solapamiento (< 199 líneas).
library;

import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/widgets/navigation/nano_dock_geometry.dart'
    show nanoDockBottomReserve;
import '../../application/models_notifier.dart';
import '../../application/models_state.dart';
import 'model_screen_helpers.dart';
import 'model_storage_summary_card.dart';
import 'models_catalog_header.dart';
import 'models_category_grid.dart';
import 'models_category_header.dart';
import 'models_desktop_rust_scanner_card.dart';
import 'models_desktop_search_bar.dart';
import 'models_list_section.dart';
import 'models_search_and_filter.dart';
import 'models_top_nav_tabs.dart';

part 'models_landscape_panes.part.dart';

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
  });

  /// Ajusta navegación y filtros al panel lateral ancho sin cambiar el scroll móvil.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isExplorar = activeTab == ModelsCatalogTab.explorar;
    final isSearching = searchController.text.isNotEmpty;
    final isCategorySelected =
        isExplorar && activeFilter != 'Todos' && !isSearching;
    final isDefaultExplore =
        isExplorar && activeFilter == 'Todos' && !isSearching;

    final bottomReserve = nanoDockBottomReserve(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final viewKey = ValueKey('${activeTab.name}|$activeFilter|$isSearching');

    return LayoutBuilder(
      builder: (context, constraints) {
        final wideDesktop = constraints.maxWidth >= 900;
        final outerH = wideDesktop ? 12.0 : NanoSpacing.sm;
        final gutter = wideDesktop ? 12.0 : 6.0;
        final leftWidth = wideDesktop
            ? math.max(330.0, math.min(constraints.maxWidth * 0.27, 410.0))
            : math.max(230.0, constraints.maxWidth * 0.36);

        final isLight = Theme.of(context).brightness == Brightness.light;
        return ColoredBox(
          color: wideDesktop && isLight
              ? Theme.of(
                  context,
                ).colorScheme.surfaceContainerLow.withValues(alpha: 0.55)
              : Colors.transparent,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: outerH),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLeftControlPane(
                  colors,
                  leftWidth: leftWidth,
                  gutter: gutter,
                  bottomReserve: bottomReserve,
                  wideDesktop: wideDesktop,
                  isDefaultExplore: isDefaultExplore,
                  isCategorySelected: isCategorySelected,
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.outlineVariant.withValues(
                    alpha: isLight ? 0.35 : 0.16,
                  ),
                ),
                _buildRightCatalogPane(
                  colors,
                  viewKey: viewKey,
                  gutter: gutter,
                  bottomReserve: bottomReserve,
                  reduced: reduced,
                  isDefaultExplore: isDefaultExplore,
                  isCategorySelected: isCategorySelected,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
