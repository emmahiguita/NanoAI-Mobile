import 'package:flutter/material.dart';
import 'package:nanoai/core/services/api_credential_selection.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';

/// Muestra la configuración que usa el chat y abre su gestión de claves.
class ChatApiConnectionBadge extends StatelessWidget {
  const ChatApiConnectionBadge({super.key, required this.connection});

  final ApiProviderConnection connection;

  /// Identifica la clave elegida sin mostrar su valor ni afirmar una prueba remota.
  @override
  Widget build(BuildContext context) {
    final config = connection.config;
    final credential = connection.credentials.firstOrNull;
    final scheme = Theme.of(context).colorScheme;
    final details = [
      if (config.model.isNotEmpty) config.model else 'Falta modelo',
      if (credential != null) credential.label else 'Falta clave',
    ];
    return ListTile(
      dense: true,
      leading: Icon(Icons.cloud_outlined, color: scheme.primary),
      title: Text('API del chat · ${config.provider.label}', maxLines: 1),
      subtitle: Text(
        details.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              McpApiProviderSettingsCard(initialProvider: config.provider),
        ),
      ),
    );
  }
}
