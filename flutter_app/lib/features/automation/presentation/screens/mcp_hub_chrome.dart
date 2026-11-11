part of 'mcp_skills_hub_screen.dart';

/// Presentación MCP: chrome; no ejecuta herramientas.
extension _McpHubChrome on _McpSkillsHubScreenState {
  /// Integra las pestañas solo cuando caben junto a las acciones y al drawer.
  Widget _buildHeader(
    BuildContext context,
    AutomationVisualPalette visual,
    bool inlineTabs,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: inlineTabs ? 0 : 2,
      ),
      child: NanoDrawerHeader(
        child: Row(
          children: [
            Semantics(
              label: 'Regresar',
              button: true,
              child: IconButton(
                icon: const Icon(Icons.arrow_back_rounded, size: 22),
                color: visual.text,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Skills y MCP',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: visual.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            if (inlineTabs)
              Flexible(
                flex: 2,
                child: _buildTabBarPill(visual, isLandscape: true),
              ),
            IconButton(
              tooltip: 'Centro de plugins',
              icon: const Icon(Icons.extension_rounded, size: 20),
              color: visual.accent,
              onPressed: () => NanoPluginCenterSheet.show(context),
            ),
            Semantics(
              label: 'Actualizar herramientas',
              button: true,
              child: IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                color: visual.accent,
                onPressed: _refreshingCatalog
                    ? null
                    : () => _refreshCatalog(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cápsula flotante con el cristal compartido, sin marco ni banda rectangular.
  Widget _buildTabBar(AutomationVisualPalette visual) {
    return Align(
      alignment: Alignment.center,
      child: _buildTabBarPill(visual, isLandscape: false),
    );
  }

  /// Píldora de cristal con los chips de pestañas compartida entre vertical y horizontal.
  Widget _buildTabBarPill(
    AutomationVisualPalette visual, {
    required bool isLandscape,
  }) {
    return GlassSurface(
      margin: EdgeInsets.fromLTRB(
        isLandscape ? 4 : 16,
        isLandscape ? 0 : 4,
        isLandscape ? 4 : 16,
        isLandscape ? 0 : 8,
      ),
      padding: const EdgeInsets.all(3),
      radius: 26,
      borderWidth: 0,
      depth: 0.35,
      interactive: false,
      child: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) => Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final tab in [
              (0, 'Herramientas'),
              (1, 'Registro'),
              (2, 'Conexiones'),
            ])
              ChoiceChip(
                label: Text(tab.$2),
                selected: _tabController.index == tab.$1,
                showCheckmark: false,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.transparent,
                selectedColor: visual.accentSoft,
                labelStyle: TextStyle(
                  fontSize: isLandscape ? 11 : 12,
                  fontWeight: FontWeight.w600,
                  color: _tabController.index == tab.$1
                      ? visual.accent
                      : visual.textMuted,
                ),
                onSelected: (_) => _tabController.animateTo(
                  tab.$1,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Alterna lectura agrupada y topología; ambas usan la misma instantánea.
  Widget _buildCapabilitiesTab(AutomationVisualPalette visual) {
    if (_showGraph) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Mapa visual de capacidades',
                    style: TextStyle(color: visual.textMuted, fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _update(() => _showGraph = false),
                  icon: const Icon(Icons.view_list_rounded, size: 18),
                  label: const Text('Ver lista'),
                ),
              ],
            ),
          ),
          Expanded(child: _buildLiveGraphTab(visual)),
        ],
      );
    }
    return McpToolsBrowser(
      registry: ref.watch(mcpConnectionRegistryProvider),
      onToggleGraph: () => _update(() => _showGraph = true),
    );
  }
}
