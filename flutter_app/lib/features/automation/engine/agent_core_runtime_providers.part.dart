part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Proveedores base del runtime: ejecución, verificación, política, Linux y
// memoria de conversación.
// ---------------------------------------------------------------------------

/// Ejecutor real sobre el canal de accesibilidad.
final agentExecutorProvider = Provider<AgentExecutor>((ref) {
  return NanoAgentExecutor(api: NanoRuntimeApi.instance);
});

/// Verificador de postcondiciones que comparte el snapshot del executor e
/// incorpora el lector factual de estado de plataforma (app en primer plano y Linux).
final agentVerifierProvider = Provider<AgentVerifier>((ref) {
  final executor = ref.watch(agentExecutorProvider);
  return ActionVerifier(
    snapshotFn: executor.snapshot,
    platformReader: PlatformVerificationRouter(
      snapshotFn: executor.snapshot,
      systemStateSource: () => NanoRuntimeApi.instance.systemState(),
    ),
  );
});

/// Política de gobernanza con el registro canónico de tools.
final policyEngineProvider = Provider<PolicyEngine>((ref) {
  return PolicyEngine(
    registry: ToolRegistry.builtin,
    confirmationPolicy: (toolName) => AutomationPolicy(
      ref.read(settingsProvider).agentAutomationMode,
    ).requiresConfirmation(toolName),
  );
});

/// Adaptador Linux del agente sobre el backend CORE compartido con el Terminal.
final linuxToolAdapterProvider = Provider<LinuxToolAdapter>((ref) {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    return LinuxToolAdapter(backend: DesktopLinuxExecutionBackend());
  }
  return LinuxToolAdapter(
    backend: ShellExecutorLinuxBackend(
      ShellExecutor(rootfs: RootfsManager.instance),
    ),
  );
});

/// Journal durable único para todas las fronteras de commit del módulo.
final executionJournalProvider = Provider<ExecutionJournal>((ref) {
  return SharedPreferencesExecutionJournal();
});

/// Almacén SQLite de asignación de agente por conversación.
final conversationAssignmentStoreProvider =
    Provider<SqliteConversationAssignmentStore>((ref) {
      return SqliteConversationAssignmentStore();
    });

/// Memoria aislada y acotada por conversación (WA-MEM-08).
final conversationMemoryStoreProvider = Provider<ConversationMemoryStore>((
  ref,
) {
  return SqliteConversationMemoryStore(
    assignments: ref.watch(conversationAssignmentStoreProvider),
  );
});

/// Fuente factual compartida de la situación actual clasificada por SurfaceClassifier.
final currentSituationSourceProvider = Provider<CurrentSituationSource>((ref) {
  final executor = ref.watch(agentExecutorProvider);
  const classifier = SurfaceClassifier();
  return () async {
    final snapshot = await executor.snapshot();
    if (snapshot == null || snapshot.isEmpty) return null;
    return classifier.classify(
      ScreenGraph.fromSnapshot(snapshot),
      observedAt: snapshot.capturedAt,
    );
  };
});
