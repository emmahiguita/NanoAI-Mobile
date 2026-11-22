import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

import '../../../engine/execution/handlers/mcp_manifest_pin_guard.dart';
import '../../../engine/mcp/http_mcp_client.dart';
import '../../../engine/mcp/stdio_mcp_client.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/mcp_store_catalog.dart';
import '../../../engine/mcp/mcp_server_persistence.dart';
import '../../automation_visual_theme.dart';

part 'mcp_store_item_card.dart';
part 'mcp_store_metadata.dart';
part 'mcp_store_connect.dart';
part 'mcp_store_connection_operation.dart';
part 'mcp_store_form.dart';
part 'mcp_store_field.part.dart';
part 'mcp_store_form_actions.dart';

Future<void> disconnectMcpStoreServer({
  required BuildContext context,
  required String serverId,
  required String serverName,
  required McpConnectionRegistry registry,
  required McpServerPersistence persistence,
}) async {
  try {
    await persistence.remove(serverId);
    await McpManifestPinGuard.clearForServer(serverId);
    await registry.unregister(serverId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Servidor $serverName desconectado.')),
      );
    }
  } catch (_) {
    await registry.unregister(serverId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Servidor desconectado de esta sesión; no se pudo guardar la eliminación.',
          ),
        ),
      );
    }
  }
}
