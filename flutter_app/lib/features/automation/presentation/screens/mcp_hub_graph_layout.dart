part of 'mcp_skills_hub_screen.dart';

/// Calcula la rama activa y la distribución radial equilibrada en el mundo 3D.
extension _McpHubGraphLayout on _McpSkillsHubScreenState {
  /// Resuelve nodos raíz/satélites según la rama seleccionada sin invocar herramientas.
  ({
    McpGraphNode? selected,
    List<McpGraphNode> servers,
    List<McpGraphNode> branch,
    ({Size worldSize, List<McpGraphNode> nodes, List<McpGraphEdge> links}) layout,
  })
  _resolveBranchConstellation(AutomationVisualPalette visual) {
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
    final root = selected ?? all.first;
    return (
      selected: selected,
      servers: servers,
      branch: branch,
      layout: _layoutConstellation(root, branch),
    );
  }

  /// Distribuye satélites en un único anillo limpio (<= 12) o doble anillo simétrico.
  ({Size worldSize, List<McpGraphNode> nodes, List<McpGraphEdge> links})
  _layoutConstellation(McpGraphNode root, List<McpGraphNode> branch) {
    final total = branch.length;
    final dim = total <= 12 ? 600.0 : (total <= 22 ? 820.0 : 980.0);
    final center = Offset(dim * 0.5, dim * 0.5);
    final nodes = <McpGraphNode>[_positionNode(root, center)];

    if (total <= 12) {
      final radius = total <= 6 ? 178.0 : (total <= 9 ? 196.0 : 214.0);
      for (var i = 0; i < total; i++) {
        final angle = 2 * math.pi * (i / total) - math.pi / 2;
        nodes.add(
          _positionNode(
            branch[i],
            center + Offset(math.cos(angle) * radius, math.sin(angle) * radius),
          ),
        );
      }
    } else {
      const innerCap = 10;
      for (var i = 0; i < total; i++) {
        final Offset pos;
        if (i < innerCap) {
          final angle = 2 * math.pi * (i / innerCap) - math.pi / 2;
          pos = center + Offset(math.cos(angle) * 192.0, math.sin(angle) * 192.0);
        } else {
          final ring = 1 + (i - innerCap) ~/ 14;
          final posInRing = (i - innerCap) % 14;
          final remaining = total - (innerCap + (ring - 1) * 14);
          final count = math.min(remaining, 14);
          final stagger = ring.isOdd ? (math.pi / count) : 0.0;
          final angle = 2 * math.pi * (posInRing / count) - math.pi / 2 + stagger;
          final radius = 295.0 + 104.0 * (ring - 1);
          pos = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
        }
        nodes.add(_positionNode(branch[i], pos));
      }
    }

    final links = [
      for (final node in nodes.skip(1))
        McpGraphEdge(from: root.id, to: node.id, color: node.statusColor),
    ];
    return (worldSize: Size(dim, dim), nodes: nodes, links: links);
  }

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
