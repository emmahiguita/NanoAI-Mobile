// mcp_skills_status_resolver.dart — Estado factual unificado de servidores MCP y Skills de Nano.
// QUÉ HACE: Calcula cuántos MCP y skills reales tiene Nano y cuáles están funcionando o apagados.
// CÓMO FUNCIONA: Cruza `McpConnectionRegistry`, `NanoPhoneMcpController`, `NanoPluginManager`,
//   Accesibilidad Android, disponibilidad Linux y conteos de `PromptSkillStore`/`SkillStore`.
// POR QUÉ EXISTE: Evita listas vacías y centraliza la lógica factual de estado (< 200 líneas, SRP).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../browser/application/nano_plugin_manager.dart';
import '../../../application/bot/bot_skills_catalog.dart';
import '../../../domain/bot/bot_skill.dart';
import '../../../engine/agent_dependencies.dart';
import '../../../engine/mcp/mcp_client_port.dart';
import '../../../engine/mcp/mcp_connection_registry.dart';
import '../../../engine/mcp/nano_phone_mcp_controller.dart';
import '../../../executors/linux/linux_automation_executor_provider.dart';
import '../../screens/mcp_platform_status.dart';
import 'mcp_skills_status_models.dart';

export 'mcp_skills_status_models.dart';

/// Resuelve en tiempo real los estados de MCP y skills desde los providers dueños.
NanoMcpSkillsSnapshot resolveNanoMcpSkillsSnapshot(
  WidgetRef ref, {
  int promptSkillsTotal = 0,
  int promptSkillsActive = 0,
  int approvedSkillsCount = 0,
  int draftSkillsCount = 0,
}) {
  final registry = ref.watch(mcpConnectionRegistryProvider);
  final phoneMcp = ref.watch(nanoPhoneMcpControllerProvider);
  final pluginState = ref.watch(nanoPluginManagerProvider);
  final pluginManager = ref.read(nanoPluginManagerProvider.notifier);
  final accessibility = ref.watch(mcpAccessibilityStatusProvider).valueOrNull;
  final linuxAvailable = ref.watch(linuxAutomationExecutorProvider).isAvailable ||
      registry.connectedServerIds.contains('nano-linux');

  final servers = _buildServers(registry: registry, phoneMcp: phoneMcp, accessibility: accessibility);
  final connectedMcpCount = registry.connectedServerIds.length;
  final skills = [
    for (final skill in BotSkillsCatalog.allSkills)
      _resolveSkill(
        skill: skill,
        pluginManager: pluginManager,
        accessibility: accessibility,
        linuxAvailable: linuxAvailable,
        connectedMcpCount: connectedMcpCount,
      ),
  ];
  final enabledPlugins = NanoPluginCatalog.all
      .where((p) => pluginState[p.id] ?? p.enabledByDefault)
      .length;

  return NanoMcpSkillsSnapshot(
    servers: servers,
    skills: skills,
    enabledPluginsCount: enabledPlugins,
    totalPluginsCount: NanoPluginCatalog.all.length,
    promptSkillsTotal: promptSkillsTotal,
    promptSkillsActive: promptSkillsActive,
    approvedSkillsCount: approvedSkillsCount,
    draftSkillsCount: draftSkillsCount,
  );
}

List<McpServerLiveEntry> _buildServers({
  required McpConnectionRegistry registry,
  required NanoPhoneMcpController phoneMcp,
  required bool? accessibility,
}) {
  final failures = {
    for (final f in registry.lastSnapshot?.failures ?? const []) f.serverId: f.reason,
  };
  final toolsByServer = <String, int>{};
  for (final tool in registry.lastTools.values) {
    toolsByServer[tool.serverId] = (toolsByServer[tool.serverId] ?? 0) + 1;
  }

  final phoneState = phoneMcp.isRunning
      ? NanoCapabilityState.active
      : phoneMcp.lastError != null
      ? NanoCapabilityState.error
      : NanoCapabilityState.off;

  final entries = <McpServerLiveEntry>[
    McpServerLiveEntry(
      id: 'nano.phone.local',
      title: 'Servidor MCP del Teléfono',
      transportLabel: 'HTTP Local 127.0.0.1:${phoneMcp.port}',
      state: phoneState,
      toolCount: phoneMcp.toolCount,
      detail: phoneMcp.isRunning
          ? 'Activo para clientes externos (agy, codex, opencode)'
          : phoneMcp.lastError ?? 'Apagado · enciéndelo para exponer herramientas locales',
      isPhoneLocal: true,
    ),
  ];

  for (final server in registry.servers) {
    final raw = registry.client(server.id)?.state ?? McpConnectionState.disconnected;
    final state = switch (raw) {
      McpConnectionState.connected => NanoCapabilityState.active,
      McpConnectionState.connecting => NanoCapabilityState.connecting,
      McpConnectionState.failed => NanoCapabilityState.error,
      McpConnectionState.disconnected => NanoCapabilityState.off,
    };
    final detail = failures[server.id] ??
        (server.id == 'device' && state == NanoCapabilityState.active && accessibility == false
            ? 'Navegador/sistema listos · acciones UI requieren Accesibilidad'
            : state == NanoCapabilityState.active
            ? (registry.hasDiscoverySnapshot ? 'Funcionando' : 'Conectado · verificando catálogo')
            : state == NanoCapabilityState.connecting
            ? 'Conectando...'
            : 'Apagado o sin inicializar');

    entries.add(
      McpServerLiveEntry(
        id: server.id,
        title: server.displayName,
        transportLabel: _transportLabel(server.transport),
        state: state,
        toolCount: toolsByServer[server.id] ?? 0,
        detail: detail,
        isRemote: server.transport == McpTransportKind.streamableHttp ||
            server.transport == McpTransportKind.sse ||
            server.transport == McpTransportKind.stdio,
      ),
    );
  }
  return entries;
}

NanoSkillLiveEntry _resolveSkill({
  required BotSkill skill,
  required NanoPluginManager pluginManager,
  required bool? accessibility,
  required bool linuxAvailable,
  required int connectedMcpCount,
}) => switch (skill.id) {
  'skill_whatsapp' => _pluginCheck(
      skill,
      pluginManager.isToolEnabled('whatsapp.send_message') ||
          pluginManager.isToolEnabled('whatsapp.send'),
      'messaging_assistant',
      'plugin Mensajería',
    ),
  'skill_browser' => _pluginCheck(skill, pluginManager.isToolEnabled('browser.open'), 'web_automation', 'plugin Web'),
  'skill_browser_ai' => _pluginCheck(skill, pluginManager.isToolEnabled('browser.ai.ask'), 'web_automation', 'Automatización Web'),
  'skill_mcp' => !pluginManager.isToolEnabled('mcp.read')
      ? NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.off, statusLabel: 'Apagada · plugin MCP desactivado', pluginIdToEnable: 'mcp_connectors')
      : NanoSkillLiveEntry(
          skill: skill,
          state: connectedMcpCount > 0 ? NanoCapabilityState.active : NanoCapabilityState.off,
          statusLabel: connectedMcpCount > 0 ? 'Funcionando ($connectedMcpCount MCP activos)' : 'Sin servidores MCP conectados',
        ),
  'skill_linux' => !pluginManager.isToolEnabled('linux.exec')
      ? NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.off, statusLabel: 'Apagada · plugin Linux desactivado', pluginIdToEnable: 'linux_embedded')
      : linuxAvailable
      ? NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.active, statusLabel: 'Funcionando')
      : NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.error, statusLabel: 'Apagada · abre Terminal para iniciar rootfs'),
  'skill_android_ui' => accessibility == true
      ? NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.active, statusLabel: 'Funcionando')
      : NanoSkillLiveEntry(
          skill: skill,
          state: NanoCapabilityState.off,
          statusLabel: accessibility == false ? 'Apagada · falta Accesibilidad Android' : 'Sin verificar · pulsa Actualizar',
          needsAccessibility: true,
        ),
  _ => NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.active, statusLabel: 'Funcionando · integrada'),
};

NanoSkillLiveEntry _pluginCheck(BotSkill skill, bool enabled, String pluginId, String label) => enabled
    ? NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.active, statusLabel: 'Funcionando')
    : NanoSkillLiveEntry(skill: skill, state: NanoCapabilityState.off, statusLabel: 'Apagada · $label desactivado', pluginIdToEnable: pluginId);

String _transportLabel(McpTransportKind t) => switch (t) {
  McpTransportKind.inProcess => 'Interno',
  McpTransportKind.androidBinder => 'Android nativo',
  McpTransportKind.streamableHttp => 'HTTP remoto',
  McpTransportKind.sse => 'SSE remoto',
  McpTransportKind.stdio => 'Stdio local',
  McpTransportKind.webSocketBridge => 'WebSocket',
};
