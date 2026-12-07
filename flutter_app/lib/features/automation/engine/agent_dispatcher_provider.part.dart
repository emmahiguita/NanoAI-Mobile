// agent_dispatcher_provider.part.dart — Proveedores de Resolución de Modelo y AgentToolDispatcher.
// QUÉ HACE: Construye `automationModelResolverProvider` y `agentDispatcherProvider` inyectando
//   ejecutores locales, MCP, Linux y automatización de Nano Browser (`browserDomToolHandlerProvider`).
// CÓMO FUNCIONA: Delega el cableado detallado del navegador a `agent_browser_dom_provider.part.dart`.
// POR QUÉ EXISTE: Mantiene el composition root modular y bajo el límite de 199 líneas (SRP).

part of 'agent_dependencies.dart';

/// Resolución Modelo ↔ Automation: soporta modelos locales (`.litertlm`, `.gguf`, `.mnn`)
/// y destinos remotos (`Antigravity CLI agy`, `API Cloud`, `Servidor PC`).
final automationModelResolverProvider = Provider<AutomationModelResolver>((ref) {
  String? resolveRemoteOrLocalPath(String preferredPath) {
    final remoteCfg = ref.read(remoteInferenceConfigProvider);
    if (remoteCfg.isRemote) return remoteCfg.virtualModelPath;
    if (isRunnableModelPath(preferredPath)) return preferredPath;
    return null;
  }

  return AutomationModelResolver(
    mode: () => ref.read(settingsProvider).automationModelMode,
    chatModelPath: () {
      final remoteCfg = ref.read(remoteInferenceConfigProvider);
      if (remoteCfg.isRemote) return remoteCfg.virtualModelPath;
      final livePath = ref.read(chatProvider).activeModelPath;
      if (livePath != null && livePath.trim().isNotEmpty && isRunnableModelPath(livePath)) {
        return livePath;
      }
      final settingsPath = ref.read(settingsProvider).chatModelPath;
      if (isRunnableModelPath(settingsPath)) return settingsPath;
      try {
        final modelsState = ref.read(modelsProvider);
        for (final d in modelsState.detected) {
          if (isRunnableModelPath(d.path)) return d.path;
        }
        for (final m in modelsState.models) {
          if (isRunnableModelPath(m.localPath)) return m.localPath;
        }
      } catch (_) {}
      return settingsPath;
    },
    automationModelPath: () =>
        resolveRemoteOrLocalPath(ref.read(settingsProvider).automationModelPath),
    modelPathExists: isRunnableModelPath,
  );
});

/// Dispatcher central con todas sus dependencias gobernadas por PolicyEngine.
final Provider<AgentToolDispatcher> agentDispatcherProvider =
    Provider<AgentToolDispatcher>((ref) {
  ref.watch(surfaceAutoHealerProvider);
  final api = NanoRuntimeApi.instance;
  final executor = ref.watch(agentExecutorProvider);
  final gateway = ref.watch(browserAiGatewayProvider);
  final browserTabNotifier = ref.read(browserTabProvider.notifier);
  return AgentToolDispatcher(
    executor: executor,
    registry: ToolRegistry.builtin,
    policy: ref.watch(policyEngineProvider),
    verifier: ref.watch(agentVerifierProvider),
    linuxHandler: DesktopAwareLinuxToolHandler(
      adapter: ref.watch(linuxToolAdapterProvider),
    ),
    semanticLinuxHandler: ref.watch(semanticLinuxToolHandlerProvider),
    router: ref.watch(actionPathRouterProvider),
    launchPackage: api.agentLaunchPackage,
    globalAction: api.agentGlobalAction,
    swipe: api.agentSwipe,
    longPress: api.agentLongPressAt,
    executionJournal: ref.watch(executionJournalProvider),
    currentSituationSource: ref.watch(currentSituationSourceProvider),
    voiceOutputEnabled: () => ref.read(settingsProvider).voiceEnabled,
    systemIntentLauncher: ref.watch(systemIntentLauncherProvider),
    mcpConnectionRegistry: ref.watch(mcpConnectionRegistryProvider),
    installedAppCatalog: ref.watch(installedAppCatalogProvider),
    mcpHandler: McpToolHandler(
      mcpConnectionRegistry: ref.watch(mcpConnectionRegistryProvider),
      telemetryBus: ref.read(mcpTelemetryBusProvider),
    ),
    dynamicRegistry: ref.watch(dynamicToolRegistryProvider),
    alarmHandler: ref.watch(alarmToolHandlerProvider),
    appInspectorHandler: ref.watch(appInspectorToolHandlerProvider),
    diagnosticsHandler: ref.watch(systemDiagnosticsToolHandlerProvider),
    adbHandler: ref.watch(adbToolHandlerProvider),
    benchmarkHandler: ref.watch(benchmarkToolHandlerProvider),
    browserAgentHandler: BrowserAgentToolHandler(gateway: gateway),
    browserAiAdapter: BrowserAiToolAdapter(gateway),
    browserDomHandler: ref.watch(browserDomToolHandlerProvider),
    webHandler: WebToolHandler(
      onOpenInBrowser: (url, {bool newTab = false}) =>
          _openOrNavigateBrowserTab(browserTabNotifier, url, newTab: newTab),
      onOpenInAgentProfile: (url, agentId) {
        browserTabNotifier.addAgentTab(agentId, initialUrl: url);
      },
    ),
    platformStateReader: PlatformVerificationRouter(
      snapshotFn: ref.watch(agentExecutorProvider).snapshot,
      linuxAdapter: ref.watch(linuxToolAdapterProvider),
      systemStateSource: () => NanoRuntimeApi.instance.systemState(),
    ),
    systemGraphSource: () => ref.read(systemGraphProvider.future),
    devicePermissionsSource: () => NanoRuntimeApi.instance.devicePermissionStatus(),
    shizukuStatusSource: () => NanoRuntimeApi.instance.queryShizukuStatus(),
    openPermissionSource: (kind) => switch (kind) {
      'accessibility' => NanoRuntimeApi.instance.openAccessibilitySettings(),
      'notificaciones' => NanoRuntimeApi.instance.openNotificationAccessSettings(),
      'archivos' => NanoRuntimeApi.instance.openAllFilesAccessSettings(),
      'runtime' => NanoRuntimeApi.instance.requestRuntimePermissions(),
      _ => Future.value(false),
    },
    formalToolBridge: (call) async {
      final router = ref.read(formalToolRouterProvider);
      final rawArgs = <String, dynamic>{
        if (call.args != null) ...call.args!,
        if (call.textArg != null && !((call.args ?? const {}).containsKey('query')))
          'query': call.textArg,
      };
      final res = await router.dispatch(
        ToolRequest(
          toolId: call.tool,
          arguments: rawArgs,
          caller: const AgentIdentity(role: AgentCallerRole.system),
          environment: const ToolExecutionEnvironment.foreground(),
        ),
      );
      if (res.executionSucceeded) {
        return res.output?.toString() ?? '[tool] ${call.tool} completado.';
      }
      return '[tool:${call.tool}] ${res.failure?.message ?? res.executionStatus.name}';
    },
  );
});
