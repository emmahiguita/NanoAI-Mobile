import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_local_tool_policy.dart';
import '../../../engine/mcp/mcp_tool.dart';
import 'mcp_tool_preparation.dart';
import 'mcp_hub_search_field.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

/// Catálogo observado, agrupado por servidor. Buscar o abrir no invoca herramientas.
class McpToolsBrowser extends StatefulWidget {
  const McpToolsBrowser({
    super.key,
    required this.registry,
    this.onToggleGraph,
  });

  final McpConnectionRegistry registry;
  final VoidCallback? onToggleGraph;

  @override
  State<McpToolsBrowser> createState() => _McpToolsBrowserState();
}

class _McpToolsBrowserState extends State<McpToolsBrowser> {
  String _query = '';

  /// Busca en el catálogo local y abre detalles sin ejecutar herramientas.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = isLandscape
        ? kNanoBarScrollReserveLandscape
        : kNanoBarScrollReserve;
    final tools = widget.registry.lastTools.values
        .where((t) => ('${t.serverId} ${t.name} ${t.description}')
            .toLowerCase()
            .contains(_query))
        .toList()
      ..sort((a, b) => a.qualifiedName.compareTo(b.qualifiedName));

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isLandscape
            ? (constraints.maxWidth - 40) / 2
            : constraints.maxWidth - 32;
        final rows = <Widget>[];
        String? lastServer;
        for (final tool in tools) {
          if (lastServer != tool.serverId) {
            lastServer = tool.serverId;
            final client = widget.registry.client(tool.serverId);
            rows.add(
              SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                    '${client?.descriptor.displayName ?? tool.serverId} · ${_stateLabel(client?.state)}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
            );
          }
          rows.add(
            SizedBox(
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
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tool.description.isEmpty ? 'Sin descripción.' : tool.description,
                          maxLines: isLandscape ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          McpLocalToolPolicy.category(tool) == McpToolCategory.read
                              ? 'Lectura local'
                              : 'Requiere confirmación',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 10,
                              ),
                        ),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                  onTap: () => showMcpToolPreparation(context, tool),
                ),
              ),
            ),
          );
        }
        if (tools.isEmpty) {
          rows.add(
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Sin herramientas para mostrar.'),
            ),
          );
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomReserve),
          children: [
            McpHubSearchField(
              hint: 'Buscar herramienta o servidor',
              onChanged: (text) => setState(() => _query = text.trim().toLowerCase()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${tools.length} herramientas · catálogo observado',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                  if (widget.onToggleGraph != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        textStyle: const TextStyle(fontSize: 11),
                      ),
                      onPressed: widget.onToggleGraph,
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

  /// Cada familia usa el símbolo Nano correspondiente a su función.
  FeatherCoreType _icon(String name) {
    if (name.contains('.fs.')) return FeatherCoreType.files;
    if (name.contains('.archive.')) return FeatherCoreType.documents;
    if (name.contains('.git.')) return FeatherCoreType.code;
    if (name.contains('.process.')) return FeatherCoreType.terminal;
    if (name.contains('observe') || name.contains('image')) {
      return FeatherCoreType.vision;
    }
    if (name.contains('diagnos')) return FeatherCoreType.system;
    return FeatherCoreType.network;
  }

  String _stateLabel(McpConnectionState? state) => switch (state) {
    McpConnectionState.connected => 'Conectado',
    McpConnectionState.connecting => 'Conectando',
    McpConnectionState.failed => 'Conexión fallida',
    _ => 'Desconectado',
  };
}
