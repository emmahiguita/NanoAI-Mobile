part of 'agent_dependencies.dart';

// ---------------------------------------------------------------------------
// Proveedores de ejecución determinista, caché, flujos y grafo del sistema.
// ---------------------------------------------------------------------------

/// Auto-reparación perceptual activa (resiliente ante cambios de UI de WhatsApp/Telegram).
final surfaceAutoHealerProvider = Provider<SurfaceAutoHealer>((ref) {
  return globalSurfaceAutoHealer;
});

/// Estabilidad del árbol semántico (C4): espera asentamiento bounded.
final stabilityGateProvider = Provider<StabilityGate>((ref) {
  return StabilityGate(snapshotFn: ref.watch(agentExecutorProvider).snapshot);
});

/// Router de ruta de ejecución (C6): comparte el estado real de Linux.
final actionPathRouterProvider = Provider<ActionPathRouter>((ref) {
  return ActionPathRouter(
    linuxAvailable: () => ref.read(linuxToolAdapterProvider).isAvailable,
  );
});

/// Memoria de ejecuciones verificadas (C7): única por app, en memoria.
final experienceCacheProvider = Provider<ExperienceCache>((ref) {
  return ExperienceCache();
});

/// Memoria de transiciones verificadas (AUT-MEM-01): sugiere orden de
/// recuperación; el navigator siempre reobserva y verifica en pantalla.
final verifiedTransitionMemoryProvider = Provider<VerifiedTransitionMemory>(
  (ref) => VerifiedTransitionMemory(),
);

/// Verificador del objetivo final (C3), sobre el mismo executor del dispatcher.
final goalVerifierProvider = Provider<GoalVerifier>((ref) {
  final executor = ref.watch(agentExecutorProvider);
  return GoalVerifier(
    executor: executor,
    stateReader: PlatformVerificationRouter(
      snapshotFn: executor.snapshot,
      linuxAdapter: ref.watch(linuxToolAdapterProvider),
      systemStateSource: () => NanoRuntimeApi.instance.systemState(),
    ),
  );
});

/// Ejecutor de flujos deterministas (C8): flujo verificado → ejecución sin LLM.
final nanoFlowExecutorProvider = Provider<NanoFlowExecutor>((ref) {
  return NanoFlowExecutor(
    dispatcher: ref.watch(agentDispatcherProvider),
    goalVerifier: ref.watch(goalVerifierProvider),
  );
});

/// Inventario factual del sistema (A2): frontera MethodChannel → interface.
final systemInventoryProvider = Provider<SystemInventory>((ref) {
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    return const DesktopSystemInventory();
  }
  return MethodChannelSystemInventory();
});

/// Catálogo de apps instaladas/launchable (A2): cachea y resuelve paquetes.
final installedAppCatalogProvider = Provider<InstalledAppCatalog>((ref) {
  return InstalledAppCatalog(ref.watch(systemInventoryProvider));
});

/// Resolvedor determinista de "abre <app>" grounded.
final appLaunchResolverProvider = Provider<AppLaunchResolver>((ref) {
  return AppLaunchResolver(ref.watch(installedAppCatalogProvider));
});

/// Registro formal de capacidades y perfiles de apps (6 niveles de madurez).
final appCapabilityRegistryProvider = Provider<AppCapabilityRegistry>((ref) {
  return AppCapabilityRegistry(catalog: ref.watch(installedAppCatalogProvider));
});

/// Mecanismo de espera reactivo basado en eventos nativos de accesibilidad.
final eventDrivenWaiterProvider = Provider<EventDrivenWaiter>((ref) {
  return EventDrivenWaiter();
});

/// Orquestador multi-paso desacoplado de CandidatePipeline.
final workflowExecutorProvider = Provider<WorkflowExecutor>((ref) {
  return WorkflowExecutor(
    dispatcher: ref.watch(agentDispatcherProvider),
    waiter: ref.watch(eventDrivenWaiterProvider),
    capabilityRegistry: ref.watch(appCapabilityRegistryProvider),
    verifier: ref.watch(agentVerifierProvider) as ActionVerifier?,
  );
});

/// Navegación de sistema allowlisted (A3).
final systemIntentLauncherProvider = Provider<SystemIntentLauncher>((ref) {
  return MethodChannelSystemIntentLauncher();
});

/// Constructor del modelo factual del dispositivo mediante probes pasivos reales.
final systemGraphBuilderProvider = Provider<SystemGraphBuilder>((ref) {
  return SystemGraphBuilder(
    inventory: ref.watch(systemInventoryProvider),
    catalog: ref.watch(installedAppCatalogProvider),
    probes: [
      const StaticSystemCapabilityProbe(),
      AccessibilityCapabilityProbe(() async {
        final s = await NanoRuntimeApi.instance.devicePermissionStatus();
        return s['accessibility'] == true;
      }),
      NotificationCapabilityProbe(() async {
        final s = await NanoRuntimeApi.instance.devicePermissionStatus();
        return s['notificationAccess'] == true;
      }),
      LinuxCapabilityProbe(() async {
        final installed = await LinuxDistributionRegistry.instance
            .getInstalledDistributions();
        if (installed.isNotEmpty) return true;
        final adapter = ref.watch(linuxToolAdapterProvider);
        return adapter.isAvailable;
      }),
      ShizukuCapabilityProbe(ref.watch(shizukuAvailabilityProvider)),
      const SystemIntentCapabilityProbe(),
    ],
  );
});

/// Disponibilidad factual de Shizuku (instalación + binder + autorización).
final shizukuAvailabilityProvider = Provider<ShizukuAvailabilityProvider>((
  ref,
) {
  return MethodChannelShizukuAvailabilityProvider();
});

/// SystemGraph real construido de forma asíncrona para Candidate-First y governance.
final systemGraphProvider = FutureProvider<SystemGraph>((ref) {
  return ref.watch(systemGraphBuilderProvider).build();
});
