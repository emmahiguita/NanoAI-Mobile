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
    final bottomReserve = isLandscape
        ? kNanoBarScrollReserveLandscape
        : kNanoBarScrollReserve;

    if (isLandscape) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 1,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 6, 8, bottomReserve),
              children: [
                const McpApiConnectionsSection(),
                const Divider(height: 12),
                ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(Icons.menu_book_outlined, size: 20),
                  title: const Text('Skills de Nano', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Instrucciones y prompts', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SkillManagerScreen()),
                  ),
                ),
                ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(Icons.add_link_rounded, size: 20),
                  title: const Text('Conectar servidor MCP', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: const Text('URL y token HTTP', style: TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 18),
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
                McpRegistryCatalogSection(visual: visual, onConnect: _connectFromHub),
                const SizedBox(height: 12),
                Text(
                  'Conectores incluidos por Nano',
                  style: Theme.of(context).textTheme.titleSmall,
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
                    onDisconnect: () => disconnectMcpStoreServer(
                      context: context,
                      serverId: item.id,
                      serverName: item.name,
                      registry: registry,
                      persistence: persistence,
                    ),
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
        const McpApiConnectionsSection(),
        const Divider(height: 24),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: const Text('Skills de Nano'),
          subtitle: const Text('Importar y administrar instrucciones'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SkillManagerScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.add_link_rounded),
          title: const Text('Conectar servidor MCP'),
          subtitle: const Text('URL del servidor y token de acceso'),
          trailing: const Icon(Icons.chevron_right_rounded),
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
        ),
        const SizedBox(height: 16),
        McpRegistryCatalogSection(visual: visual, onConnect: _connectFromHub),
        const SizedBox(height: 20),
        Text(
          'Conectores incluidos por Nano',
          style: Theme.of(context).textTheme.titleMedium,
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
            onDisconnect: () => disconnectMcpStoreServer(
              context: context,
              serverId: item.id,
              serverName: item.name,
              registry: registry,
              persistence: persistence,
            ),
          ),
      ],
    );
  }

  /// Todos los accesos pasan por el mismo formulario y registro de MCP.
  void _connectFromHub(McpStoreItem item) => showMcpStoreConnectDialog(
    context: context,
    item: item,
    registry: ref.read(mcpConnectionRegistryProvider),
    persistence: ref.read(mcpServerPersistenceProvider),
    onConnected: (message) => ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message))),
  );
}
