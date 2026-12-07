part of 'mcp_skills_hub_screen.dart';

/// Actualiza catálogo, conteos reales de skills y registro una vez; nunca actualiza desmontada.
extension _McpHubRefresh on _McpSkillsHubScreenState {
  /// Dispara descubrimiento inicial de servidores MCP y lectura de skills al abrir el módulo.
  Future<void> _initHubOverview() async {
    if (!mounted) return;
    unawaited(_loadSkillCounts());
    try {
      await ref.read(mcpConnectionRegistryProvider).ensureToolsDiscovered();
    } catch (_) {}
    if (mounted) _update(() {});
  }

  /// Hidrata conteos reales de SKILL.md y skills aprendidas desde almacenamiento persistente.
  Future<void> _loadSkillCounts() async {
    try {
      final promptStore = ref.read(promptSkillStoreProvider);
      final verifiedStore = ref.read(skillStoreProvider);
      await Future.wait([promptStore.load(), verifiedStore.load()]);
      if (!mounted) return;
      final prompts = promptStore.all();
      _update(() {
        _promptSkillsTotal = prompts.length;
        _promptSkillsActive = prompts.where((s) => s.enabled).length;
        _approvedSkillsCount = verifiedStore.approved().length;
        _draftSkillsCount = verifiedStore.allDrafts().length;
      });
    } catch (_) {}
  }

  Future<void> _refreshCatalog(BuildContext context) async {
    if (!mounted || _refreshingCatalog) return;
    _update(() => _refreshingCatalog = true);
    ref.invalidate(mcpAccessibilityStatusProvider);
    try {
      final snapshot = await ref
          .read(mcpConnectionRegistryProvider)
          .refreshTools();
      if (!mounted) return;
      await Future.wait([_loadJournal(), _loadSkillCounts()]);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            snapshot.failures.isEmpty
                ? 'Catálogo consultado: ${snapshot.tools.length} herramientas.'
                : 'Catálogo parcial: ${snapshot.tools.length} herramientas; '
                      '${snapshot.failures.length} servidores con error.',
          ),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar el catálogo MCP.'),
          ),
        );
      }
    } finally {
      if (mounted) _update(() => _refreshingCatalog = false);
    }
  }
}
