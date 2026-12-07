// models_landscape_panes.part.dart — Panel derecho perezoso del catálogo de modelos en modo apaisado (< 195 líneas).
part of 'models_landscape_view.dart';

extension _ModelsLandscapePanes on ModelsLandscapeView {
  /// Columna izquierda de control en PC/apaisado (cabecera, pestañas 2×2, buscador y escáner Rust).
  Widget _buildLeftControlPane(
    NanoColors colors, {
    required double leftWidth,
    required double gutter,
    required double bottomReserve,
    required bool wideDesktop,
    required bool isDefaultExplore,
    required bool isCategorySelected,
  }) => SizedBox(
    width: leftWidth,
    child: ListView(
      padding: EdgeInsets.only(right: gutter, bottom: bottomReserve),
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
          wrapItems: true,
        ),
        const SizedBox(height: 10),
        if (wideDesktop) ...[
          ModelsDesktopSearchBar(
            controller: searchController,
            onChanged: onSearchChanged,
          ),
          const SizedBox(height: 10),
        ],
        ModelsSearchAndFilter(
          controller: searchController,
          activeFilter: activeFilter,
          onFilterChanged: onFilterChanged,
          onSearchChanged: onSearchChanged,
          isCompact: true,
          showFilters:
              activeTab == ModelsCatalogTab.explorar &&
              !isDefaultExplore &&
              !isCategorySelected,
          onClose: () => onFilterChanged('Todos'),
        ),
        if (wideDesktop) ...[
          ModelsDesktopRustScannerCard(
            detectedCount: state.detected.length,
            totalInstalledGb: totalInstalledGb,
            isScanning: state.scanning,
            onScanUniversal: () => notifier.scanStorageAll(),
            onImportFile: () => notifier.pickCustomModelFile(),
          ),
          const SizedBox(height: 8),
        ],
        if (!wideDesktop &&
            (activeTab == ModelsCatalogTab.descargas ||
                activeTab == ModelsCatalogTab.instalados ||
                activeFilter == 'SD / Local')) ...[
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
  );

  /// Panel derecho animado con categorías en grilla (PC) o lista paginada de modelos.
  Widget _buildRightCatalogPane(
    NanoColors colors, {
    required Key viewKey,
    required double gutter,
    required double bottomReserve,
    required bool reduced,
    required bool isDefaultExplore,
    required bool isCategorySelected,
  }) => Expanded(
    child: AnimatedSwitcher(
      duration: reduced ? Duration.zero : NanoMotionDurations.standard,
      switchInCurve: NanoMotionCurves.emphasized,
      child: CustomScrollView(
        key: viewKey,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(left: gutter, top: 4),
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
                            padding: const EdgeInsets.only(bottom: 10),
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
                        showGroupCounts:
                            activeTab != ModelsCatalogTab.instalados,
                        loadingDetectedUri: state.loadingDetectedUri,
                        notifier: notifier,
                        onShowDetails: onShowDetails,
                      ),
                    ],
                  ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: bottomReserve)),
        ],
      ),
    ),
  );
}
