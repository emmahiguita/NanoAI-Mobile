part of 'mcp_skills_hub_screen.dart';

/// Presentación MCP: chrome; no ejecuta herramientas.
extension _McpHubChrome on _McpSkillsHubScreenState {
  /// QUÉ HACE: Construye el encabezado superior del Hub MCP con acceso al Centro de Plugins.
  /// CÓMO FUNCIONA: Expone botón de regreso, título contextual, acceso a `NanoPluginCenterSheet` y recarga.
  /// POR QUÉ: Permite habilitar/deshabilitar dominios de plugins de Nano sin salir del Hub.
  Widget _buildHeader(BuildContext context, AutomationVisualPalette visual) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        children: [
          Semantics(
            label: 'Regresar',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, size: 24),
              color: visual.text,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MCP y APIs',
                  style: TextStyle(
                    color: visual.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Centro de plugins',
            icon: const Icon(Icons.extension_rounded, size: 20),
            color: visual.accent,
            onPressed: () => NanoPluginCenterSheet.show(context),
          ),
          Semantics(
            label: 'Refrescar Catálogo & Tools',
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
    );
  }

  /// Cápsula flotante con el cristal compartido, sin marco ni banda rectangular.
  /// Los chips envuelven etiquetas completas y conservan el TabController existente.
  Widget _buildTabBar(AutomationVisualPalette visual) {
    return Align(
      alignment: Alignment.center,
      child: GlassSurface(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        padding: const EdgeInsets.all(4),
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
                    fontSize: 12,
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
      ),
    );
  }

  /// Alterna lectura agrupada y topología; ambas usan la misma instantánea.
  Widget _buildCapabilitiesTab(AutomationVisualPalette visual) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Catálogo de capacidades',
                style: TextStyle(color: visual.textMuted, fontSize: 12),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: 12),
              ),
              onPressed: () => _update(() => _showGraph = !_showGraph),
              icon: Icon(
                _showGraph
                    ? Icons.view_list_rounded
                    : Icons.account_tree_outlined,
              ),
              label: Text(_showGraph ? 'Ver lista' : 'Mapa visual'),
            ),
          ],
        ),
      ),
      Expanded(
        child: _showGraph
            ? _buildLiveGraphTab(visual)
            : McpToolsBrowser(
                registry: ref.watch(mcpConnectionRegistryProvider),
              ),
      ),
    ],
  );
}
