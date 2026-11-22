part of 'mcp_store_components.dart';

/// Abre la misma pantalla para cualquier servidor HTTP. Los conectores
/// internos solo actualizan su catálogo ya registrado.
Future<void> showMcpStoreConnectDialog({
  required BuildContext context,
  required McpStoreItem item,
  required McpConnectionRegistry registry,
  required McpServerPersistence persistence,
  required ValueChanged<String> onConnected,
}) async {
  if (item.transport == McpTransportKind.androidBinder) {
    if (registry.client(item.id) == null) {
      onConnected('El conector local de Nano no está registrado.');
      return;
    }
    try {
      final snapshot = await registry.refreshTools();
      if (!context.mounted) return;
      final failure = snapshot.failures
          .where((failure) => failure.serverId == item.id)
          .firstOrNull;
      final connected =
          registry.client(item.id)?.state == McpConnectionState.connected;
      final count = snapshot.tools.values
          .where((tool) => tool.serverId == item.id)
          .length;
      onConnected(
        failure != null
            ? failure.reason
            : connected
            ? '${item.name} · $count herramientas disponibles.'
            : '${item.name} no está conectado.',
      );
    } on Object {
      if (context.mounted) {
        onConnected('No se pudo consultar el conector local.');
      }
    }
    return;
  }

  final message = await Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) => _McpConnectionScreen(
        item: item,
        registry: registry,
        persistence: persistence,
      ),
    ),
  );
  if (context.mounted && message != null) onConnected(message);
}
