import 'package:flutter/material.dart';

import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_server_persistence.dart';
import '../../automation_visual_theme.dart';
import 'mcp_store_components.dart' show disconnectMcpStoreServer;

/// Muestra nombres y estado observado, también para los servidores personalizados.
class McpConnectedServersSection extends StatelessWidget {
  const McpConnectedServersSection({
    super.key,
    required this.registry,
    required this.persistence,
    required this.visual,
  });

  final McpConnectionRegistry registry;
  final McpServerPersistence persistence;
  final AutomationVisualPalette visual;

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
    final scheme = Theme.of(context).colorScheme;
    final details = [
      _stateLabel(state),
      remote ? 'Servidor remoto' : 'Integrado en Nano',
      if (state == McpConnectionState.connected)
        if (snapshot == null)
          'Catálogo pendiente'
        else if (snapshot.failures.any(
          (failure) => failure.serverId == server.id,
        ))
          'Catálogo no disponible'
        else
          '${snapshot.tools.values.where((tool) => tool.serverId == server.id).length} herramientas',
    ];
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(
        state == McpConnectionState.connected
            ? Icons.link_rounded
            : Icons.link_off_rounded,
        size: 20,
        color: state == McpConnectionState.connected
            ? scheme.primary
            : scheme.onSurfaceVariant,
      ),
      title: Text(
        server.displayName,
        style: TextStyle(color: visual.text, fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        details.join(' · '),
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
          : null,
    );
  }

  /// Traduce los estados de conexión reales para que no se confundan con errores técnicos.
  String _stateLabel(McpConnectionState state) => switch (state) {
    McpConnectionState.connected => 'conectado',
    McpConnectionState.connecting => 'conectando',
    McpConnectionState.failed => 'falló',
    McpConnectionState.disconnected => 'desconectado',
  };
}
