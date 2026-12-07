// mcp_skills_status_models.dart — Modelos de estado operativo de MCP y Skills de Nano.
// QUÉ HACE: Define los DTOs inmutables para representar servidores MCP, skills reales y conteos.
// CÓMO FUNCIONA: Es consumido por `mcp_skills_status_resolver.dart` y las vistas del Hub MCP.
// POR QUÉ EXISTE: Separa modelos de estado de la lógica de resolución para cumplir SRP y < 200 líneas.
library;

import '../../../domain/bot/bot_skill.dart';

/// Estado operativo observable de un servidor MCP o skill.
enum NanoCapabilityState { active, off, connecting, error }

/// Resumen vivo de un servidor MCP (local del teléfono, integrado o remoto).
class McpServerLiveEntry {
  const McpServerLiveEntry({
    required this.id,
    required this.title,
    required this.transportLabel,
    required this.state,
    required this.toolCount,
    required this.detail,
    this.isPhoneLocal = false,
    this.isRemote = false,
  });

  final String id;
  final String title;
  final String transportLabel;
  final NanoCapabilityState state;
  final int toolCount;
  final String detail;
  final bool isPhoneLocal;
  final bool isRemote;
}

/// Estado operativo real de una skill del catálogo oficial de Nano.
class NanoSkillLiveEntry {
  const NanoSkillLiveEntry({
    required this.skill,
    required this.state,
    required this.statusLabel,
    this.pluginIdToEnable,
    this.needsAccessibility = false,
  });

  final BotSkill skill;
  final NanoCapabilityState state;
  final String statusLabel;
  final String? pluginIdToEnable;
  final bool needsAccessibility;
}

/// Conteos reales de skills, plugins y servidores MCP de Nano.
class NanoMcpSkillsSnapshot {
  const NanoMcpSkillsSnapshot({
    required this.servers,
    required this.skills,
    required this.enabledPluginsCount,
    required this.totalPluginsCount,
    required this.promptSkillsTotal,
    required this.promptSkillsActive,
    required this.approvedSkillsCount,
    required this.draftSkillsCount,
  });

  final List<McpServerLiveEntry> servers;
  final List<NanoSkillLiveEntry> skills;
  final int enabledPluginsCount;
  final int totalPluginsCount;
  final int promptSkillsTotal;
  final int promptSkillsActive;
  final int approvedSkillsCount;
  final int draftSkillsCount;

  int get activeServersCount =>
      servers.where((s) => s.state == NanoCapabilityState.active).length;

  int get activeSkillsCount =>
      skills.where((s) => s.state == NanoCapabilityState.active).length;
}
