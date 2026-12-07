// mcp_tools_browser.dart — Vista principal de MCPs conectados, skills reales y herramientas observadas.
// QUÉ HACE: Muestra en un solo desplazamiento los servidores MCP (funcionando/apagados), las skills
//   reales de Nano con su estado y las herramientas MCP observadas para inspección.
// CÓMO FUNCIONA: Combina [McpStatusOverviewSection] con la lista agrupada de `registry.lastTools`.
// POR QUÉ EXISTE: Evita pantalla vacía cuando no hay herramientas o hay servidores apagados (< 200 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

import '../../../engine/mcp/mcp_client_port.dart' show McpRemoteTool;
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_local_tool_policy.dart';
import '../../../engine/mcp/mcp_tool.dart';
import 'mcp_skills_status_resolver.dart';
import 'mcp_status_overview_section.dart';
import 'mcp_status_rows.dart';
import 'mcp_tool_preparation.dart';

/// Catálogo observado, estado de servidores MCP y skills reales. Abrir no invoca tools.
class McpToolsBrowser extends ConsumerWidget {
  const McpToolsBrowser({
    super.key,
    required this.registry,
    this.query = '',
    this.promptSkillsTotal = 0,
    this.promptSkillsActive = 0,
    this.approvedSkillsCount = 0,
    this.draftSkillsCount = 0,
    this.onToggleGraph,
    this.onRetryDiscovery,
    this.onOpenConnections,
    this.onSkillsReturned,
  });

  final McpConnectionRegistry registry;
  final String query;
  final int promptSkillsTotal;
  final int promptSkillsActive;
  final int approvedSkillsCount;
  final int draftSkillsCount;
  final VoidCallback? onToggleGraph;
  final VoidCallback? onRetryDiscovery;
  final VoidCallback? onOpenConnections;
  final VoidCallback? onSkillsReturned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve;
    final normalizedQuery = query.trim().toLowerCase();
    final snapshot = resolveNanoMcpSkillsSnapshot(
      ref,
      promptSkillsTotal: promptSkillsTotal,
      promptSkillsActive: promptSkillsActive,
      approvedSkillsCount: approvedSkillsCount,
      draftSkillsCount: draftSkillsCount,
    );
    final tools = registry.lastTools.values
        .where((t) => '${t.serverId} ${t.name} ${t.description}'.toLowerCase().contains(normalizedQuery))
        .toList()
      ..sort((a, b) => a.qualifiedName.compareTo(b.qualifiedName));

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isLandscape ? (constraints.maxWidth - 40) / 2 : constraints.maxWidth - 32;
        final rows = _buildToolRows(context, scheme, tools, cardWidth, isLandscape);
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomReserve),
          children: [
            McpStatusOverviewSection(
              snapshot: snapshot,
              query: query,
              onRetryDiscovery: onRetryDiscovery ?? () => registry.refreshTools(),
              onOpenConnections: onOpenConnections ?? () {},
              onSkillsReturned: onSkillsReturned,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${tools.length} herramientas MCP · catálogo observado',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (onToggleGraph != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        textStyle: const TextStyle(fontSize: 11),
                      ),
                      onPressed: onToggleGraph,
                      icon: const Icon(Icons.account_tree_outlined, size: 16),
                      label: const Text('Mapa visual'),
                    ),
                ],
              ),
            ),
            Wrap(spacing: 8, runSpacing: 4, children: rows),
          ],
        );
      },
    );
  }

  List<Widget> _buildToolRows(
    BuildContext context, ColorScheme scheme, List<McpRemoteTool> tools, double cardWidth, bool isLandscape,
  ) {
    if (tools.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Ningún servidor activo publicó herramientas aún. Usa "Comprobar MCP" o conecta un servidor en Conexiones.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
      ];
    }
    final rows = <Widget>[];
    String? lastServer;
    for (final tool in tools) {
      if (lastServer != tool.serverId) {
        lastServer = tool.serverId;
        final client = registry.client(tool.serverId);
        rows.add(
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(
                '${client?.descriptor.displayName ?? tool.serverId} · '
                '${capabilityBadge(capabilityStateFromMcp(client?.state))}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        );
      }
      rows.add(_buildToolCard(context, scheme, tool, cardWidth, isLandscape));
    }
    return rows;
  }

  Widget _buildToolCard(
    BuildContext context, ColorScheme scheme, McpRemoteTool tool, double cardWidth, bool isLandscape,
  ) => SizedBox(
    width: cardWidth,
    child: Card(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: isLandscape,
        visualDensity: isLandscape ? VisualDensity.compact : VisualDensity.standard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        leading: FeatherCoreIcon(type: _icon(tool.name), size: 22, framed: false),
        title: Text(tool.name, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tool.description.isEmpty ? 'Sin descripción.' : tool.description,
              maxLines: isLandscape ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
            Text(
              McpLocalToolPolicy.category(tool) == McpToolCategory.read ? 'Lectura local' : 'Requiere confirmación',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 10),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
        onTap: () => showMcpToolPreparation(context, tool),
      ),
    ),
  );

  FeatherCoreType _icon(String name) {
    if (name.contains('.fs.')) return FeatherCoreType.files;
    if (name.contains('.archive.')) return FeatherCoreType.documents;
    if (name.contains('.git.')) return FeatherCoreType.code;
    if (name.contains('.process.')) return FeatherCoreType.terminal;
    if (name.contains('observe') || name.contains('image')) return FeatherCoreType.vision;
    if (name.contains('diagnos')) return FeatherCoreType.system;
    return FeatherCoreType.network;
  }
}
