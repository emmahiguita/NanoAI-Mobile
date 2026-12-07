// mcp_status_overview_section.dart — Resumen vivo de servidores MCP y skills reales de Nano.
// QUÉ HACE: Muestra en la pestaña principal qué MCP están funcionando o apagados y cuántas skills
//   reales tiene Nano operativas, con acciones directas para activar plugins, reconectar o abrir Skills.
// CÓMO FUNCIONA: Consume [NanoMcpSkillsSnapshot], usa un único [GlassSurface] superior y delega
//   las filas reutilizables a `mcp_status_rows.dart`.
// POR QUÉ EXISTE: Evita que el módulo "Skills y MCP" aparezca vacío o desincronizado (< 200 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import '../../../../browser/presentation/widgets/nano_plugin_center_sheet.dart';
import '../../automation_visual_theme.dart';
import '../../screens/skill_manager_screen.dart';
import 'mcp_skills_status_models.dart';
import 'mcp_status_rows.dart';

/// Cabecera viva de estado MCP + lista de servidores y skills reales de Nano.
class McpStatusOverviewSection extends StatelessWidget {
  const McpStatusOverviewSection({
    super.key,
    required this.snapshot,
    required this.query,
    required this.onRetryDiscovery,
    required this.onOpenConnections,
    this.onSkillsReturned,
  });

  final NanoMcpSkillsSnapshot snapshot;
  final String query;
  final VoidCallback onRetryDiscovery;
  final VoidCallback onOpenConnections;
  final VoidCallback? onSkillsReturned;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final q = query.trim().toLowerCase();
    final filteredServers = snapshot.servers
        .where(
          (s) =>
              q.isEmpty ||
              '${s.title} ${s.transportLabel} ${s.detail}'.toLowerCase().contains(q),
        )
        .toList();
    final filteredSkills = snapshot.skills
        .where(
          (s) =>
              q.isEmpty ||
              '${s.skill.name} ${s.skill.category} ${s.skill.toolNames.join(' ')}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryCard(context, visual),
        const SizedBox(height: 12),
        Text(
          'Servidores MCP · ${snapshot.activeServersCount}/${snapshot.servers.length} funcionando',
          style: TextStyle(color: visual.text, fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final server in filteredServers)
          McpServerLiveRow(
            server: server,
            visual: visual,
            onRetryDiscovery: onRetryDiscovery,
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Skills reales de Nano · ${snapshot.activeSkillsCount}/${snapshot.skills.length} activas',
                style: TextStyle(color: visual.text, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SkillManagerScreen()),
                );
                onSkillsReturned?.call();
              },
              child: const Text('Administrar', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        Text(
          'SKILL.md: ${snapshot.promptSkillsActive}/${snapshot.promptSkillsTotal} · '
          'Aprobadas: ${snapshot.approvedSkillsCount} · '
          'Plugins: ${snapshot.enabledPluginsCount}/${snapshot.totalPluginsCount}',
          style: TextStyle(color: visual.textMuted, fontSize: 11.5),
        ),
        const SizedBox(height: 6),
        for (final entry in filteredSkills)
          NanoSkillLiveTile(entry: entry, visual: visual),
        const Divider(height: 22),
      ],
    );
  }

  Widget _buildSummaryCard(BuildContext context, AutomationVisualPalette visual) {
    final phoneCtrl = snapshot.servers.where((s) => s.isPhoneLocal).firstOrNull;
    final phoneOn = phoneCtrl?.state == NanoCapabilityState.active;
    return GlassSurface(
      padding: const EdgeInsets.all(12),
      radius: 18,
      depth: 0.3,
      interactive: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _statChip(
                visual,
                label: 'MCP ${snapshot.activeServersCount}/${snapshot.servers.length}',
                active: snapshot.activeServersCount > 0,
              ),
              _statChip(
                visual,
                label: 'Skills ${snapshot.activeSkillsCount}/${snapshot.skills.length}',
                active: snapshot.activeSkillsCount > 0,
              ),
              _statChip(
                visual,
                label: 'Plugins ${snapshot.enabledPluginsCount}/${snapshot.totalPluginsCount}',
                active: snapshot.enabledPluginsCount > 0,
              ),
              _statChip(visual, label: phoneOn ? 'Tel MCP ON' : 'Tel MCP OFF', active: phoneOn),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                onPressed: onRetryDiscovery,
                icon: const Icon(Icons.sync_rounded, size: 16),
                label: const Text('Comprobar MCP', style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                onPressed: onOpenConnections,
                icon: const Icon(Icons.add_link_rounded, size: 16),
                label: const Text('Conectar MCP', style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                onPressed: () => NanoPluginCenterSheet.show(context),
                icon: const Icon(Icons.extension_rounded, size: 16),
                label: const Text('Plugins', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(AutomationVisualPalette visual, {required String label, required bool active}) {
    final color = active ? visual.resolvedColors.success : visual.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.7),
      ),
      child: Text(
        label,
        style: TextStyle(color: visual.text, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
