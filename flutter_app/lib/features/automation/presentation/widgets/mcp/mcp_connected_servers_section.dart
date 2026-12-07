import 'package:flutter/material.dart';

import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_server_persistence.dart';
import '../../automation_visual_theme.dart';
import 'mcp_status_rows.dart';
import 'mcp_store_components.dart' show disconnectMcpStoreServer;

/// Muestra nombres y estado observado, también para los servidores personalizados.
class McpConnectedServersSection extends StatelessWidget {
  const McpConnectedServersSection({
    super.key,
    required this.registry,
    required this.persistence,
    required this.visual,
    this.onRetryDiscovery,
  });

  final McpConnectionRegistry registry;
  final McpServerPersistence persistence;
  final AutomationVisualPalette visual;
  final VoidCallback? onRetryDiscovery;

  /// Ordena los conectados primero y separa la conexión del catálogo descubierto.
  @override
  Widget build(BuildContext context) {
    final connected = registry.connectedServerIds;
    final snapshot = registry.lastSnapshot;
    final servers = registry.servers.toList()
      ..sort((first, second) {
        final order = (connected.contains(first.id) ? 0 : 1).compareTo(
          connected.contains(second.id) ? 0 : 1,
        );
        return order == 0
            ? first.displayName.toLowerCase().compareTo(
                second.displayName.toLowerCase(),
              )
            : order;
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Servidores MCP · ${connected.length} conectados',
          style: TextStyle(
            fontFamily: 'Inter',
            color: visual.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (servers.isEmpty)
          Text(
            'Conecta un servidor Streamable HTTP para descubrir sus herramientas.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: visual.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          )
        else
          for (final server in servers) _serverRow(context, server, snapshot),
      ],
    );
  }

  /// El catálogo desconocido se muestra como pendiente, incluso con sesión abierta.
  Widget _serverRow(
    BuildContext context,
    McpServerDescriptor server,
    McpDiscoverySnapshot? snapshot,
  ) {
    final state =
        registry.client(server.id)?.state ?? McpConnectionState.disconnected;
    final remote = server.transport == McpTransportKind.streamableHttp;
    final failure = snapshot?.failures
        .where((f) => f.serverId == server.id)
        .firstOrNull;
    final capState = capabilityStateFromMcp(state);
    final details = [
      capabilityBadge(capState),
      remote ? 'Servidor remoto' : 'Integrado en Nano',
      if (failure != null)
        failure.reason
      else if (state == McpConnectionState.connected)
        if (snapshot == null)
          'Catálogo pendiente'
        else
          '${snapshot.tools.values.where((tool) => tool.serverId == server.id).length} herramientas',
    ];
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(
        capabilityIcon(capState),
        size: 20,
        color: capabilityColor(visual, capState),
      ),
      title: Text(
        server.displayName,
        style: TextStyle(color: visual.text, fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        details.join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: visual.textMuted, fontSize: 11),
      ),
      trailing: remote
          ? IconButton(
              tooltip: 'Desconectar ${server.displayName}',
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () => disconnectMcpStoreServer(
                context: context,
                serverId: server.id,
                serverName: server.displayName,
                registry: registry,
                persistence: persistence,
              ),
            )
          : state != McpConnectionState.connected && onRetryDiscovery != null
          ? TextButton(
              onPressed: onRetryDiscovery,
              child: const Text('Probar', style: TextStyle(fontSize: 11.5)),
            )
          : null,
    );
  }
}
