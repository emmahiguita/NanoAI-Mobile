part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Proveedores MCP, herramientas dinámicas y diagnóstico de sistema (SRP).
// ---------------------------------------------------------------------------

/// Bus singleton de telemetría MCP en tiempo real para el grafo y el banco de pruebas.
final mcpTelemetryBusProvider = ChangeNotifierProvider<McpExecutionTelemetryBus>(
  (ref) => McpExecutionTelemetryBus(),
);

/// Orquestador DAG paralelo conectado al despachador gobernado de Nano.
final mcpDagExecutorProvider = Provider<McpDagExecutor>(
  (ref) => McpDagExecutor(
    runGuarded: ref.watch(agentDispatcherProvider).runToolGuarded,
  ),
);

/// Persistencia de conexiones MCP remotas de Automatización.
final mcpServerPersistenceProvider = Provider<McpServerPersistence>((ref) {
  return McpServerPersistence(credentials: FlutterSecureMcpCredentialStore());
});

/// Registro runtime de conexiones MCP locales (dispositivo, móvil, Linux) y remotas.
final mcpConnectionRegistryProvider =
    ChangeNotifierProvider<McpConnectionRegistry>((ref) {
      final registry = McpConnectionRegistry();
      final persistence = ref.watch(mcpServerPersistenceProvider);
      var active = true;
      ref.onDispose(() => active = false);
      final appCatalog = ref.watch(installedAppCatalogProvider);
      final client = LocalDeviceMcpClient(
        appCatalog: appCatalog,
        agentExecutor: ref.watch(agentExecutorProvider),
        browserDomHandler: ref.watch(browserDomToolHandlerProvider),
      );
      final mobileClient = MobileAutomationMcpClient(
        executor: ref.watch(agentExecutorProvider),
        verifier: ref.watch(agentVerifierProvider),
      );
      final linuxClient = LinuxAutomationMcpClient(
        executor: ref.watch(linuxAutomationExecutorProvider),
      );
      registry.register(client);
      registry.register(mobileClient);
      registry.register(linuxClient);
      unawaited(
        restorePersistedMcpConnections(
          registry: registry,
          persistence: persistence,
          isActive: () => active,
          createClient: (saved) => saved.descriptor.transport == McpTransportKind.stdio
              ? StdioMcpClient(descriptor: saved.descriptor)
              : HttpMcpClient(
                  descriptor: saved.descriptor,
                  credentialToken: saved.credentialToken,
                ),
        ),
      );
      return registry;
    });

/// Catálogo de herramientas MCP proyectadas hacia Nano AI.
final mcpToolRegistryProvider = Provider<McpToolRegistry>((ref) {
  final connRegistry = ref.watch(mcpConnectionRegistryProvider);
  const projection = McpToolProjection();
  final tools = projection.projectAll(connRegistry.lastTools.values);
  return McpToolRegistry(tools);
});

/// Registro dinámico de herramientas (SOLID OCP).
final dynamicToolRegistryProvider = Provider<DynamicToolRegistry>((ref) {
  return DynamicToolRegistry();
});

/// Manejador de alarmas del sistema (SOLID SRP / DIP).
final alarmToolHandlerProvider = Provider<AlarmToolHandler>((ref) {
  return AlarmToolHandler();
});

/// Detector universal de capacidades del dispositivo (hardware/software agnóstico).
final universalCapabilityDetectorProvider =
    Provider<UniversalCapabilityDetector>((ref) {
      return UniversalCapabilityDetector(
        inventory: ref.watch(systemInventoryProvider),
      );
    });

/// Memoria operativa de tareas multietapa (retención y recuperación de progreso).
final taskExecutionMemoryProvider = Provider<TaskExecutionMemoryStore>((ref) {
  return TaskExecutionMemoryStore();
});

/// Inspector de aplicaciones (Nano Developer).
final appInspectorToolHandlerProvider = Provider<AppInspectorToolHandler>((
  ref,
) {
  return AppInspectorToolHandler(
    catalog: ref.watch(installedAppCatalogProvider),
    situationSource: ref.watch(currentSituationSourceProvider),
  );
});

/// Diagnósticos factuales de sistema (Nano Developer).
final systemDiagnosticsToolHandlerProvider =
    Provider<SystemDiagnosticsToolHandler>((ref) {
      return SystemDiagnosticsToolHandler(
        detector: ref.watch(universalCapabilityDetectorProvider),
      );
    });

/// Manejador de ADB inalámbrico local (Nano Developer).
final adbToolHandlerProvider = Provider<AdbToolHandler>((ref) {
  return const AdbToolHandler();
});

/// Ejecutor de benchmark de automatización móvil (comparativo con ARTEMIS/AndroidWorld).
final automationBenchmarkRunnerProvider = Provider<AutomationBenchmarkRunner>((
  ref,
) {
  return AutomationBenchmarkRunner(
    detector: ref.watch(universalCapabilityDetectorProvider),
  );
});

/// Manejador de herramienta de benchmark para el agente.
final benchmarkToolHandlerProvider = Provider<BenchmarkToolHandler>((ref) {
  return BenchmarkToolHandler(
    runner: ref.watch(automationBenchmarkRunnerProvider),
  );
});
