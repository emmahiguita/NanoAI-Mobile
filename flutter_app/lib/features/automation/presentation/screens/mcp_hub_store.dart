part of 'mcp_skills_hub_screen.dart';

/// Separa credenciales, conexiones activas y catálogo de servidores.
extension _McpHubStore on _McpSkillsHubScreenState {
  /// Presenta los accesos directos antes de los catálogos con reserva inferior.
  Widget _buildStoreTab(AutomationVisualPalette visual) {
    final registry = ref.watch(mcpConnectionRegistryProvider);
    final persistence = ref.read(mcpServerPersistenceProvider);
    final connected = registry.connectedServerIds;
    final items = _catalog.query(
      searchQuery: _storeSearchQuery,
      category: _selectedStoreCategory,
    );
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = nanoDockBottomReserve(context);

    if (isLandscape) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 1,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 6, 8, bottomReserve),
              children: [
                NanoPhoneMcpCard(visual: visual),
                const McpApiConnectionsSection(),
                const Divider(height: 12),
                _quickLinkTile(
                  visual: visual,
                  icon: Icons.menu_book_outlined,
                  title: 'Skills de Nano',
                  subtitle: 'Instrucciones y prompts',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SkillManagerScreen()),
                  ),
                ),
                _quickLinkTile(
                  visual: visual,
                  icon: Icons.add_link_rounded,
                  title: 'Conectar servidor MCP',
                  subtitle: 'URL y token HTTP',
                  onTap: () => _connectFromHub(
                    McpStoreCatalog.defaultItems.firstWhere(
                      (item) => item.id == 'mcp.remote.streamable_http',
                    ),
                  ),
                ),
                const Divider(height: 16),
                McpConnectedServersSection(
                  registry: registry,
                  persistence: persistence,
                  visual: visual,
                  onRetryDiscovery: () => _refreshCatalog(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: ListView(
              padding: EdgeInsets.fromLTRB(8, 6, 16, bottomReserve),
              children: [
                McpRegistryCatalogSection(
                  visual: visual,
                  query: _storeSearchQuery,
                  onConnect: _connectFromHub,
                ),
                const SizedBox(height: 12),
                Text(
                  'Conectores incluidos por Nano',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: visual.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                _buildStoreFilters(visual),
                const SizedBox(height: 10),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No se encontraron conectores para esta búsqueda.'),
                  ),
                for (final item in items)
                  McpStoreItemCard(
                    item: item,
                    visual: visual,
                    isConnected: connected.contains(item.id),
                    onConnect: () => _connectFromHub(item),
                    onDisconnect: () => _disconnectFromHub(item, registry, persistence),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomReserve),
      children: [
        NanoPhoneMcpCard(visual: visual),
        const McpApiConnectionsSection(),
        const Divider(height: 24),
        _quickLinkTile(
          visual: visual,
          icon: Icons.menu_book_outlined,
          title: 'Skills de Nano',
          subtitle: 'Importar y administrar instrucciones',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SkillManagerScreen()),
          ),
        ),
        _quickLinkTile(
          visual: visual,
          icon: Icons.add_link_rounded,
          title: 'Conectar servidor MCP',
          subtitle: 'URL del servidor y token de acceso',
          onTap: () => _connectFromHub(
            McpStoreCatalog.defaultItems.firstWhere(
              (item) => item.id == 'mcp.remote.streamable_http',
            ),
          ),
        ),
        const Divider(height: 28),
        McpConnectedServersSection(
          registry: registry,
          persistence: persistence,
          visual: visual,
          onRetryDiscovery: () => _refreshCatalog(context),
        ),
        const SizedBox(height: 16),
        McpRegistryCatalogSection(
          visual: visual,
          query: _storeSearchQuery,
          onConnect: _connectFromHub,
        ),
        const SizedBox(height: 20),
        Text(
          'Conectores incluidos por Nano',
          style: TextStyle(fontFamily: 'Inter', color: visual.text, fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _buildStoreFilters(visual),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No se encontraron conectores para esta búsqueda.'),
          ),
        for (final item in items)
          McpStoreItemCard(
            item: item,
            visual: visual,
            isConnected: connected.contains(item.id),
            onConnect: () => _connectFromHub(item),
            onDisconnect: () => _disconnectFromHub(item, registry, persistence),
          ),
      ],
    );
  }

  /// Fila de acceso rápido con jerarquía tipográfica uniforme para Skills y MCP.
  Widget _quickLinkTile({
    required AutomationVisualPalette visual,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => ListTile(
    dense: true,
    visualDensity: VisualDensity.compact,
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: Icon(icon, size: 20),
    title: Text(title, style: TextStyle(fontFamily: 'Inter', color: visual.text, fontSize: 14, fontWeight: FontWeight.w600)),
    subtitle: Text(subtitle, style: TextStyle(fontFamily: 'Inter', color: visual.textMuted, fontSize: 12)),
    trailing: const Icon(Icons.chevron_right_rounded, size: 18),
    onTap: onTap,
  );

  void _disconnectFromHub(McpStoreItem item, McpConnectionRegistry r, McpServerPersistence p) =>
      disconnectMcpStoreServer(context: context, serverId: item.id, serverName: item.name, registry: r, persistence: p);

  /// Todos los accesos pasan por el mismo formulario y registro de MCP.
  void _connectFromHub(McpStoreItem item) => showMcpStoreConnectDialog(
    context: context,
    item: item,
    registry: ref.read(mcpConnectionRegistryProvider),
    persistence: ref.read(mcpServerPersistenceProvider),
    onConnected: (msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg))),
  );
}
