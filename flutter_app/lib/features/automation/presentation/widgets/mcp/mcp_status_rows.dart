// mcp_status_rows.dart — Componentes compartidos de filas y badges de estado para MCP y Skills.
// QUÉ HACE: Centraliza los helpers visuales de estado y las filas reutilizables de servidores MCP
//   y skills reales de Nano para la vista principal, Conexiones y SkillManagerScreen.
// CÓMO FUNCIONA: Convierte [NanoCapabilityState] y [McpConnectionState] en icono/color/etiqueta únicos.
// POR QUÉ EXISTE: Elimina duplicación entre pantallas del Hub MCP y mantiene cada archivo < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';

import '../../../../browser/application/nano_plugin_manager.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/nano_phone_mcp_controller.dart';
import '../../automation_visual_theme.dart';
import 'mcp_skills_status_models.dart';

/// Mapea el estado de conexión MCP al estado visual unificado.
NanoCapabilityState capabilityStateFromMcp(McpConnectionState? state) => switch (state) {
  McpConnectionState.connected => NanoCapabilityState.active,
  McpConnectionState.connecting => NanoCapabilityState.connecting,
  McpConnectionState.failed => NanoCapabilityState.error,
  _ => NanoCapabilityState.off,
};

Color capabilityColor(AutomationVisualPalette visual, NanoCapabilityState state) =>
    switch (state) {
      NanoCapabilityState.active => visual.resolvedColors.success,
      NanoCapabilityState.connecting => visual.accent,
      NanoCapabilityState.error => visual.resolvedColors.warning,
      NanoCapabilityState.off => visual.textMuted,
    };

IconData capabilityIcon(NanoCapabilityState state) => switch (state) {
  NanoCapabilityState.active => Icons.check_circle_rounded,
  NanoCapabilityState.connecting => Icons.sync_rounded,
  NanoCapabilityState.error => Icons.error_outline_rounded,
  NanoCapabilityState.off => Icons.power_settings_new_rounded,
};

String capabilityBadge(NanoCapabilityState state) => switch (state) {
  NanoCapabilityState.active => 'Funcionando',
  NanoCapabilityState.connecting => 'Conectando',
  NanoCapabilityState.error => 'Con error / apagado',
  NanoCapabilityState.off => 'Apagado',
};

/// Fila viva de servidor MCP con indicador claro y control de encendido o prueba.
class McpServerLiveRow extends ConsumerWidget {
  const McpServerLiveRow({
    super.key,
    required this.server,
    required this.visual,
    required this.onRetryDiscovery,
  });

  final McpServerLiveEntry server;
  final AutomationVisualPalette visual;
  final VoidCallback onRetryDiscovery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = capabilityColor(visual, server.state);
    final phoneCtrl = ref.read(nanoPhoneMcpControllerProvider);
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(capabilityIcon(server.state), color: color, size: 19),
      title: Text(
        '${server.title} · ${server.toolCount} tools',
        style: TextStyle(color: visual.text, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${capabilityBadge(server.state)} · ${server.transportLabel} · ${server.detail}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: visual.textMuted, fontSize: 11),
      ),
      trailing: server.isPhoneLocal
          ? Switch.adaptive(
              value: server.state == NanoCapabilityState.active,
              onChanged: phoneCtrl.isBusy ? null : (_) => phoneCtrl.toggle(),
            )
          : server.state != NanoCapabilityState.active
          ? TextButton(
              onPressed: onRetryDiscovery,
              child: const Text('Probar', style: TextStyle(fontSize: 11.5)),
            )
          : null,
    );
  }
}

/// Fila viva de una skill real de Nano con acción directa si requiere plugin o ajuste.
class NanoSkillLiveTile extends ConsumerWidget {
  const NanoSkillLiveTile({
    super.key,
    required this.entry,
    required this.visual,
    this.showToolsList = false,
  });

  final NanoSkillLiveEntry entry;
  final AutomationVisualPalette visual;
  final bool showToolsList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = capabilityColor(visual, entry.state);
    final subtitleText = showToolsList
        ? '${entry.statusLabel} · ${entry.skill.toolNames.join(', ')}'
        : '${entry.skill.category} · ${entry.statusLabel}';
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: showToolsList ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(entry.skill.icon, color: color, size: 19),
      title: Text(
        '${entry.skill.name} (${entry.skill.toolNames.length} tools)',
        style: TextStyle(color: visual.text, fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitleText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: entry.state == NanoCapabilityState.active ? color : visual.textMuted,
          fontSize: 11,
        ),
      ),
      trailing: entry.pluginIdToEnable != null
          ? TextButton(
              onPressed: () => ref
                  .read(nanoPluginManagerProvider.notifier)
                  .setEnabled(entry.pluginIdToEnable!, true),
              child: const Text('Activar', style: TextStyle(fontSize: 11.5)),
            )
          : entry.needsAccessibility
          ? TextButton(
              onPressed: () => NanoRuntimeApi.instance.openAccessibilitySettings(),
              child: const Text('Ajustes', style: TextStyle(fontSize: 11.5)),
            )
          : Icon(Icons.check_circle_rounded, color: color, size: 16),
    );
  }
}
