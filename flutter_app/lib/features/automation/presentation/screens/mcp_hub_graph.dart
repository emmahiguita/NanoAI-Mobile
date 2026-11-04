part of 'mcp_skills_hub_screen.dart';

/// Explora ramas reales del catálogo sin reducir toda la topología a una miniatura.
extension _McpHubGraph on _McpSkillsHubScreenState {
  /// Selecciona una rama y redistribuye sus nodos; inspeccionar nunca ejecuta tools.
  Widget _buildLiveGraphTab(AutomationVisualPalette visual) {
    final registry = ref.watch(mcpConnectionRegistryProvider);
    final system = ref.watch(systemGraphProvider).valueOrNull;
    final all = _platformNodes(
      visual,
      const Offset(390, 80),
      system?.device.model ?? 'Android sin detectar',
      system?.apps.length,
    );
    final edges = <McpGraphEdge>[];
    _appendServers(visual, all, edges);
    final servers = all.where((n) => n.type == McpGraphNodeType.mcp).toList();
    final selected = servers.where((n) => n.id == _graphServer).firstOrNull;
    final branch = selected == null
        ? all
              .where((n) => n.type != McpGraphNodeType.tool && n.id != 'core')
              .toList()
        : all
              .where(
                (n) =>
                    n.metadata['server_id'] == selected.metadata['server_id'] &&
                    n.type == McpGraphNodeType.tool,
              )
              .toList();
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final rowHeight = 160.0 * (textScale < 1 ? 1 : textScale);
    final root = selected ?? all.first;
    final nodes = <McpGraphNode>[_positionNode(root, const Offset(390, 80))];
    for (var i = 0; i < branch.length; i++) {
      nodes.add(
        _positionNode(
          branch[i],
          Offset(150 + (i % 3) * 240, rowHeight + 90 + (i ~/ 3) * rowHeight),
        ),
      );
    }
    final links = [
      for (final node in nodes.skip(1))
        McpGraphEdge(from: root.id, to: node.id, color: node.statusColor),
    ];
    final height = rowHeight + 190 + ((branch.length + 2) ~/ 3) * rowHeight;
    return Column(
      children: [
        GlassSurface(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          radius: 20,
          borderWidth: 0,
          depth: 0,
          interactive: false,
          child: DropdownButtonFormField<String>(
            key: ValueKey(selected?.id),
            initialValue: selected?.id ?? 'overview',
            isExpanded: true,
            style: TextStyle(color: visual.text, fontSize: 13),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            items: [
              const DropdownMenuItem(
                value: 'overview',
                child: Text('Nano · vista general'),
              ),
              for (final server in servers)
                DropdownMenuItem(
                  value: server.id,
                  child: Text(server.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _update(() => _graphServer = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            '${branch.length} nodos · arrastra y amplía · toca para inspeccionar',
            style: TextStyle(fontSize: 11, color: visual.textMuted),
          ),
        ),
        Expanded(
          child: McpGraphViewport(
            key: ValueKey('${root.id}:${nodes.map((n) => n.id).join(',')}'),
            canvasSize: Size(780, height),
            visual: visual,
            child: Stack(
              children: [
                CustomPaint(
                  size: Size(780, height),
                  painter: McpGraphEdgePainter(nodes: nodes, edges: links),
                ),
                for (final node in nodes)
                  Positioned(
                    left: node.offset.dx - 90,
                    top: node.offset.dy - 50,
                    child: McpGraphNodeWidget(
                      node: node,
                      visual: visual,
                      onTap: () => showMcpNodeDetailsSheet(
                        context: context,
                        node: node,
                        visual: visual,
                        onTestTool: (target) => showMcpToolTestDialog(
                          context: context,
                          node: target,
                          registry: registry,
                          visual: visual,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Conserva identidad, esquema y estado observado al cambiar solo la posición.
  McpGraphNode _positionNode(McpGraphNode node, Offset offset) => McpGraphNode(
    id: node.id,
    title: node.title,
    subtitle: node.subtitle,
    type: node.type,
    offset: offset,
    icon: node.icon,
    statusColor: node.statusColor,
    metadata: node.metadata,
  );
}
