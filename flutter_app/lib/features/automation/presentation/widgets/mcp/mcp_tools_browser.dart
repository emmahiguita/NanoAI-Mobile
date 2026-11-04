import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/feather_core_icon.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_local_tool_policy.dart';
import '../../../engine/mcp/mcp_tool.dart';
import 'mcp_tool_preparation.dart';
import 'mcp_hub_search_field.dart';

/// Catálogo observado, agrupado por servidor. Buscar o abrir no invoca herramientas.
class McpToolsBrowser extends StatefulWidget {
  const McpToolsBrowser({super.key, required this.registry});
  final McpConnectionRegistry registry;
  @override
  State<McpToolsBrowser> createState() => _McpToolsBrowserState();
}

class _McpToolsBrowserState extends State<McpToolsBrowser> {
  String _query = '';

  /// Busca en el catálogo local y abre detalles sin ejecutar herramientas.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tools =
        widget.registry.lastTools.values
            .where(
              (t) => '${t.serverId} ${t.name} ${t.description}'
                  .toLowerCase()
                  .contains(_query),
            )
            .toList()
          ..sort((a, b) => a.qualifiedName.compareTo(b.qualifiedName));
    final rows = <Widget>[];
    String? lastServer;
    for (final tool in tools) {
      if (lastServer != tool.serverId) {
        lastServer = tool.serverId;
        final client = widget.registry.client(tool.serverId);
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              '${client?.descriptor.displayName ?? tool.serverId} · ${_stateLabel(client?.state)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        );
      }
      rows.add(
        Card(
          elevation: 0,
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            leading: FeatherCoreIcon(
              type: _icon(tool.name),
              size: 26,
              framed: false,
            ),
            title: Text(
              tool.name,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tool.description.isEmpty
                        ? 'Sin descripción publicada.'
                        : tool.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    McpLocalToolPolicy.category(tool) == McpToolCategory.read
                        ? 'Lectura local reconocida'
                        : 'Requiere confirmación',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showMcpToolPreparation(context, tool),
          ),
        ),
      );
    }
    if (tools.isEmpty) {
      rows.add(
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Sin herramientas para mostrar. Revisa las conexiones y actualiza el catálogo.',
          ),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: McpHubSearchField(
            hint: 'Buscar herramienta o servidor',
            onChanged: (text) =>
                setState(() => _query = text.trim().toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${tools.length} herramientas · catálogo observado',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: rows,
          ),
        ),
      ],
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
