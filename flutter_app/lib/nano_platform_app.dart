part of 'main.dart';

// Raíz visual y ciclo de vida UI; main conserva el arranque visible/headless.
class NanoPlatformApp extends ConsumerStatefulWidget {
  const NanoPlatformApp({super.key});

  @override
  ConsumerState<NanoPlatformApp> createState() => _NanoPlatformAppState();
}

class _NanoPlatformAppState extends ConsumerState<NanoPlatformApp>
    with WidgetsBindingObserver {
  (String, bool, double, double, double)? _cachedVisualKey;
  ThemeData? _cachedLightTheme;
  ThemeData? _cachedDarkTheme;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Aplica presupuesto de caché de imágenes adaptado a la RAM real (16/24/40 MB).
    NanoDevicePerformanceTier.instance.applyImageCacheBudget();
    _onExternalPromptReceived = (prompt) {
      AppRouter.router.go('/chat');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // El callback puede ejecutarse después de cerrar esta raíz UI.
        if (!mounted) return;
        ref.read(chatProvider.notifier).send(prompt);
      });
    };
    _applyAndroidImmersiveMode();
    unawaited(ref.read(settingsProvider.notifier).init());
    unawaited(ProjectRegistry.instance.init());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyAndroidImmersiveMode();
      // Escalona tareas de arranque no visuales para no saturar eMMC ni hilo UI al abrir.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 450), () {
          if (!mounted) return;
          unawaited(BootOrchestrator().run());
          if (defaultTargetPlatform == TargetPlatform.android) {
            unawaited(NanoRuntimeApi.instance.requestRuntimePermissions());
            ref.read(notificationEventRouterProvider);
          }
          ref.read(timeTickSchedulerProvider);
        }),
      );
    });
  }

  @override
  void dispose() {
    _onExternalPromptReceived = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _trimAppMemory({bool aggressive = false}) {
    final cache = PaintingBinding.instance.imageCache..clear();
    if (aggressive || NanoDevicePerformanceTier.instance.isLowRam) cache.clearLiveImages();
    if (aggressive) NanoSherpaWhisperStt.instance.dispose();
    ref.read(browserWebViewRegistryProvider).trimMemory(activeTabId: ref.read(browserTabProvider).activeTabId);
    ref.read(nanoLifecycleEngineProvider).trimMemory();
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    _trimAppMemory(aggressive: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      if (defaultTargetPlatform == TargetPlatform.windows) NanoRuntimeApi.instance.shutdownDesktopSpeech();
      NanoSherpaWhisperStt.instance.dispose();
      unawaited(NanoRuntimeApi.instance.engineStop());
    } else if (state == AppLifecycleState.paused && NanoDevicePerformanceTier.instance.isLowRam) {
      _trimAppMemory(aggressive: NanoDevicePerformanceTier.instance.isExtremeLowRam);
    } else if (state == AppLifecycleState.resumed && defaultTargetPlatform == TargetPlatform.android) {
      _applyAndroidImmersiveMode();
      ref.read(notificationEventRouterProvider).drainPendingEvents();
    }
  }

  void _applyAndroidImmersiveMode() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    }
  }

  /// Aplica la paleta global y conserva las preferencias de cristal en caché.
  /// Solo reconstruye `ThemeData` cuando cambia la tupla visual real.
  @override
  Widget build(BuildContext context) {
    final visual = ref.watch(
      settingsProvider.select(
        (s) => (
          s.themeMode,
          s.glassEnabled,
          s.glassOpacity,
          s.glassClarity,
          s.glassBlur,
        ),
      ),
    );
    final (themeMode, glassEnabled, glassOpacity, glassClarity, glassBlur) =
        visual;

    if (_cachedVisualKey != visual ||
        _cachedLightTheme == null ||
        _cachedDarkTheme == null) {
      final darkColors = NanoThemeCatalog.darkColorsFor(themeMode);
      final lightColors = NanoThemeCatalog.lightColorsFor(themeMode);

      _cachedLightTheme = AppTheme.buildTheme(
        lightColors,
        glassEnabled: glassEnabled,
        glassOpacity: glassOpacity,
        glassClarity: glassClarity,
        glassBlur: glassBlur,
      );

      _cachedDarkTheme = AppTheme.buildTheme(
        darkColors,
        glassEnabled: glassEnabled,
        glassOpacity: glassOpacity,
        glassClarity: glassClarity,
        glassBlur: glassBlur,
      );
      _cachedVisualKey = visual;
    }

    // Sin wrapper de orientación aquí: rotar forzaba rebuild del MaterialApp
    // completo y producía flicker ("pantalla dañada al voltearse"). La
    // orientación se resuelve DENTRO de cada pantalla vía LayoutBuilder/
    // MediaQuery, que ya manejan portrait/landscape con su propio layout.
    return MaterialApp.router(
      title: 'NanoPlatform',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const NanoDesktopScrollBehavior(),
      theme: _cachedLightTheme,
      darkTheme: _cachedDarkTheme,
      // TEMA REACTIVO: Sincronizado reactivamente con las preferencias del usuario (Claro / Oscuro / Sistema).
      themeMode: ref.watch(themeModeProvider),
      themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : NanoMotionDurations.standard,
      themeAnimationCurve: NanoMotionCurves.standardDecel,
      routerConfig: AppRouter.router,
      builder: (context, child) {
        // Las vistas flotantes están fuera del Navigator: necesitan su Overlay.
        // wrap actualiza el hijo y libera la entrada al desmontar; initialEntries
        // solo se lee al crear el estado y dejaba contenido obsoleto al reconstruir.
        final content = NanoUniversalTextScope(
          child: Material(
            type: MaterialType.transparency,
            child: Overlay.wrap(
              child: NanoExternalSurface(
                child: NanoDrawerContentInset(
                  floatingLayer: const SizedBox.shrink(),
                  navigationLayer: (layout, drawerVisible, hasInlineHeader) =>
                      NanoUniversalDrawerOverlay(
                        layout: layout,
                        drawerVisible: drawerVisible,
                        hasInlineHeader: hasInlineHeader,
                      ),
                  child: NanoDesktopScaleWrapper(
                    child: NanoUniversalDesktopNavigation(
                      router: AppRouter.router,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        if (defaultTargetPlatform != TargetPlatform.iOS) return content;
        final scheme = Theme.of(context).colorScheme;
        // Protege el contraste de la barra de estado en pantallas sin AppBar.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: scheme.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: ColoredBox(
            color: NanoThemeExtension.of(context).colors.backgroundPrimary,
            child: content,
          ),
        );
      },
    );
  }
}
