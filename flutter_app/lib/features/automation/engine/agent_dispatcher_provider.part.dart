part of 'agent_dependencies.dart';

/// Proveedor del manejador de acciones DOM sobre la pestaña activa de Nano Browser.
///
/// Conecta `BrowserWebViewRegistry` (controlador real de `flutter_inappwebview`)
/// y `BrowserTabNotifier` (URL activa validada) sin acoplar el motor de
/// automatización a los widgets de presentación.
final browserDomToolHandlerProvider = Provider<BrowserDomToolHandler>((ref) {
  return BrowserDomToolHandler(
    activeControllerSource: () {
      final activeTab = ref.read(browserTabProvider).activeTab;
      return ref.read(browserWebViewRegistryProvider).controllerFor(
            activeTab.id,
          );
    },
    activeUrlSource: () => ref.read(browserTabProvider).activeTab.url,
    openUrlFallback: (url) async {
      ref.read(browserTabProvider.notifier).addTab(initialUrl: url);
      return 'Abriendo descarga/URL en Nano Browser: $url';
    },
  );
});

/// Resolución Modelo ↔ Automation (T4.2): soporta tanto modelos locales
/// (`.litertlm`, `.gguf`, `.mnn`) como destinos remotos/API (`Antigravity CLI agy`,
/// `API Cloud` y `Servidor PC`) sin exigir un archivo local en disco cuando la API está activa.
final automationModelResolverProvider = Provider<AutomationModelResolver>((
  ref,
) {
  String? resolveRemoteOrLocalPath(String preferredPath) {
    final remoteCfg = ref.read(remoteInferenceConfigProvider);
    if (remoteCfg.isRemote) {
      return remoteCfg.virtualModelPath;
    }
    if (isRunnableModelPath(preferredPath)) {
      return preferredPath;
    }
    return null;
  }

  return AutomationModelResolver(
    mode: () => ref.read(settingsProvider).automationModelMode,
    chatModelPath: () {
      final remoteCfg = ref.read(remoteInferenceConfigProvider);
      if (remoteCfg.isRemote) {
        return remoteCfg.virtualModelPath;
      }
      final livePath = ref.read(chatProvider).activeModelPath;
      if (livePath != null &&
          livePath.trim().isNotEmpty &&
          isRunnableModelPath(livePath)) {
        return livePath;
      }
      final settingsPath = ref.read(settingsProvider).chatModelPath;
      if (isRunnableModelPath(settingsPath)) {
        return settingsPath;
      }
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
    automationModelPath: () => resolveRemoteOrLocalPath(
      ref.read(settingsProvider).automationModelPath,
    ),
    modelPathExists: isRunnableModelPath,
  );
});

/// Dispatcher con TODAS sus dependencias inyectadas (incluyendo automatización DOM
/// de Nano Browser y Antigravity CLI `agy` headless en `:nanoshell`).
final agentDispatcherProvider = Provider<AgentToolDispatcher>((ref) {
  ref.watch(surfaceAutoHealerProvider);
  final api = NanoRuntimeApi.instance;
  final executor = ref.watch(agentExecutorProvider);
  final gateway = ref.watch(browserAiGatewayProvider);
  return AgentToolDispatcher(
    executor: executor,
    registry: ToolRegistry.builtin,
    policy: ref.watch(policyEngineProvider),
    verifier: ref.watch(agentVerifierProvider),
    linuxAdapter: ref.watch(linuxToolAdapterProvider),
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
      onOpenInBrowser: (url) {
        ref.read(browserTabProvider.notifier).addTab(initialUrl: url);
      },
    ),
    platformStateReader: PlatformVerificationRouter(
      snapshotFn: ref.watch(agentExecutorProvider).snapshot,
      linuxAdapter: ref.watch(linuxToolAdapterProvider),
      systemStateSource: () => NanoRuntimeApi.instance.systemState(),
    ),
    systemGraphSource: () => ref.read(systemGraphProvider.future),
    devicePermissionsSource: () =>
        NanoRuntimeApi.instance.devicePermissionStatus(),
    shizukuStatusSource: () => NanoRuntimeApi.instance.queryShizukuStatus(),
    openPermissionSource: (kind) {
      switch (kind) {
        case 'accessibility':
          return NanoRuntimeApi.instance.openAccessibilitySettings();
        case 'notificaciones':
          return NanoRuntimeApi.instance.openNotificationAccessSettings();
        case 'archivos':
          return NanoRuntimeApi.instance.openAllFilesAccessSettings();
        case 'runtime':
          return NanoRuntimeApi.instance.requestRuntimePermissions();
        default:
          return Future.value(false);
      }
    },
  );
});
