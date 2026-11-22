part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Percepción (PerceptionMux, ObjectMemory), Koog, Skills y DraftWriter.
// ---------------------------------------------------------------------------

/// Adapta [AgentExecutor] al contrato [ScreenObserver] (DIP).
class _ExecutorScreenObserver implements ScreenObserver {
  _ExecutorScreenObserver(this._executor);
  final AgentExecutor _executor;

  @override
  Future<NanoSnapshot?> snapshot() => _executor.snapshot();
}

/// Contenedor mutable de la única instancia productiva de ObjectMemory V2
/// compartida entre PerceptionMux y AutomationCoordinator (sin split-brain).
class ObjectMemoryNotifier extends StateNotifier<NanoObjectMemory> {
  ObjectMemoryNotifier() : super(const NanoObjectMemory());

  void replace(NanoObjectMemory memory) => state = memory;
}

final objectMemoryProvider =
    StateNotifierProvider<ObjectMemoryNotifier, NanoObjectMemory>((ref) {
      return ObjectMemoryNotifier();
    });

/// Percepción orquestada (A8+A9+A16): memoria → accesibilidad → OCR → visión.
final perceptionMuxProvider = Provider<PerceptionMux>((ref) {
  final executor = ref.watch(agentExecutorProvider);
  return PerceptionMux(
    memorySource: ObjectMemoryPerceptionSource(
      () => ref.read(objectMemoryProvider),
    ),
    accessibilitySource: AccessibilityPerceptionSource(
      _ExecutorScreenObserver(executor),
    ),
    ocrSource: OcrPerceptionSource(
      const AccessibilityScreenImageProvider(),
      MlKitOcrBackend(),
    ),
    visionSource: VisionPerceptionSource(
      const AccessibilityScreenImageProvider(),
      const MlKitVisionBackend(),
    ),
    resourcePolicy: MobileVisualResourcePolicy(
      minAvailableRamMb: 512,
      availableRamMb: () async {
        final metrics = await NanoRuntimeApi.instance.getMetrics();
        final available = metrics?['ramAvailableMb'];
        return available is num && available.isFinite && available >= 0
            ? available.floor()
            : null;
      },
    ),
  );
});

/// Selector Koog (A15.8): resuelve ambigüedad Candidate-First con el runtime local.
final koogCandidateSelectorProvider = Provider<CandidateSelector>((ref) {
  return ModelGatedCandidateSelector(
    inner: KoogCandidateSelector(
      ref.read(runtimeEngineProvider.notifier).client,
    ),
    resolver: ref.watch(automationModelResolverProvider),
  );
});

/// Supervisor Koog (WA-KOOG-10): propone siguiente paso sobre candidatos existentes.
final koogSupervisorProvider = Provider<KoogSupervisor>((ref) {
  return LlmKoogSupervisor(ref.read(runtimeEngineProvider.notifier).client);
});

/// Extractor determinista de skills a partir de trazas verificadas del journal.
final skillExtractorProvider = Provider<SkillExtractor>((ref) {
  return const PolicySkillExtractor();
});

/// Store persistente de skills (drafts + aprobaciones explícitas del usuario).
final skillStoreProvider = Provider<SkillStore>((ref) {
  final store = SharedPrefsSkillStore();
  store.load();
  return store;
});

/// Recolector de skills (SKILL-01): puente best-effort entre journal y drafts.
final skillCollectorProvider = Provider<SkillCollector>((ref) {
  return SkillCollector(
    extractor: ref.watch(skillExtractorProvider),
    store: ref.watch(skillStoreProvider),
  );
});

/// Observador shadow del supervisor Koog (deshabilitado por defecto hasta validación).
final koogShadowObserverProvider = Provider<KoogShadowObserver>((ref) {
  return KoogShadowObserver(
    supervisor: ref.watch(koogSupervisorProvider),
    onDisagreement: (d) => debugPrint(
      '[koog-shadow] desacuerdo | goal="${d.contextGoal}" | '
      'autoritativo=${d.authoritative.name}'
      '${d.authoritativeCandidateId != null ? ' (${d.authoritativeCandidateId})' : ''}'
      ' | koog=${d.koogDecision.runtimeType}',
    ),
    enabled: false,
  );
});

/// Redacción de borradores de automatización (T4.3) sobre el runtime local.
final automationDraftWriterProvider = Provider<AutomationDraftWriter>((ref) {
  final engine = ref.read(runtimeEngineProvider.notifier);
  return RuntimeAutomationDraftWriter(
    resolver: ref.watch(automationModelResolverProvider),
    client: engine.client,
    ensureReady: (p) => engine.ensureReady(modelPath: p),
  );
});
