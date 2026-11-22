part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Planificador Candidate-First de producción (A13.5 / A15.7).
// ---------------------------------------------------------------------------

/// Planificador Candidate-First de producción: generator → selection →
/// governance → adapter, con SystemGraph real cargado lazy.
final candidateFirstPlannerProvider = Provider<CandidateFirstPlanner>((ref) {
  // Captura dependencias estables durante el build para no leer ref dentro del closure.
  final experienceCache = ref.watch(experienceCacheProvider);
  final installedCatalog = ref.watch(installedAppCatalogProvider);
  final executor = ref.watch(agentExecutorProvider);
  final notificationDraft = ref.watch(notificationDraftSourceProvider);
  final skillStore = ref.watch(skillStoreProvider);

  return CandidateFirstPlanner(
    generatorBuilder: (graph) {
      NanoSkill? resolveSkill(String semanticAction) {
        switch (semanticAction) {
          case 'openApp':
          case 'open_app':
            return OpenAppSkill(installedCatalog);
          case 'readNotification':
          case 'notifications':
            return ReadNotificationsSkill(defaultDeterministicCatalog);
          case 'open_system':
            return SystemNavigationSkill(
              defaultDeterministicCatalog,
              graph,
              SystemIntentCatalog.builtin,
            );
        }
        return null;
      }

      return CandidateActionGenerator([
        ApprovedSkillCandidateProvider(skillStore, resolveSkill),
        NanoFlowCandidateProvider(experienceCache),
        SystemIntentCandidateProvider(
          defaultDeterministicCatalog,
          graph,
          SystemIntentCatalog.builtin,
        ),
        InstalledAppCandidateProvider(installedCatalog),
        DeterministicCandidateProvider(defaultDeterministicCatalog),
        ScreenGraphCandidateProvider(_ExecutorScreenObserver(executor)),
        NotificationCandidateProvider(
          () => NanoRuntimeApi.instance.listActiveNotifications(),
          draftSource: notificationDraft,
        ),
        NotificationDataCandidateProvider(
          () => NanoRuntimeApi.instance.listActiveNotifications(),
        ),
        LinuxCandidateProvider(),
        McpCandidateProvider(
          ref.watch(mcpToolRegistryProvider),
          const McpToolAdapter(),
        ),
      ]);
    },
    selection: CandidateSelectionEngine(
      ranker: CandidateRanker(),
      koogSelector: ref.watch(koogCandidateSelectorProvider),
    ),
    governance: const ActionGovernancePipeline(
      firewall: IntentFirewall(),
      critic: PreActionCritic(),
      broker: PrivilegeBroker(),
    ),
    adapter: CandidateToolCallAdapter(),
    getGraph: () => ref.read(systemGraphProvider.future),
    shizukuSource: () => ref.read(shizukuAvailabilityProvider).status(),
    koogShadow: ref.watch(koogShadowObserverProvider),
  );
});
