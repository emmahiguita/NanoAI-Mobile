part of 'browser_thermal_guard.dart';

/// Niveles térmicos simplificados para regular la carga del navegador Android.
enum BrowserThermalTier {
  normal,
  elevated,
  critical;

  String get label => switch (this) {
    BrowserThermalTier.normal => 'Normal',
    BrowserThermalTier.elevated => 'Moderado',
    BrowserThermalTier.critical => 'Alto',
  };

  static BrowserThermalTier fromThermal(NanoThermalStatus status) =>
      switch (status) {
        NanoThermalStatus.moderate => BrowserThermalTier.elevated,
        NanoThermalStatus.severe ||
        NanoThermalStatus.critical ||
        NanoThermalStatus.emergency ||
        NanoThermalStatus.shutdown => BrowserThermalTier.critical,
        _ => BrowserThermalTier.normal,
      };

  /// Respaldo térmico por sensor real (`cpuTempC`) para OEMs que devuelven
  /// `PowerManager.THERMAL_STATUS_NONE` aunque el dispositivo supere 46 °C.
  static BrowserThermalTier fromTemperatureC(
    double? tempC, {
    required BrowserThermalTier current,
  }) {
    if (tempC == null || tempC <= 0) return current;
    if (tempC >= 47.0) return BrowserThermalTier.critical;
    if (tempC >= 41.0) return BrowserThermalTier.elevated;
    if (tempC <= 38.5) return BrowserThermalTier.normal;
    return current;
  }
}

/// Estado observable de protección térmica y pausa inteligente de pestañas.
class BrowserThermalGuardState {
  final NanoThermalStatus thermalStatus;
  final BrowserThermalTier tier;
  final bool autoBatteryThermalGuardEnabled;
  final int pausedTabsCount;
  final int evictedTabsCount;

  const BrowserThermalGuardState({
    this.thermalStatus = NanoThermalStatus.none,
    this.tier = BrowserThermalTier.normal,
    this.autoBatteryThermalGuardEnabled = true,
    this.pausedTabsCount = 0,
    this.evictedTabsCount = 0,
  });

  bool get isThermalEco =>
      autoBatteryThermalGuardEnabled && tier != BrowserThermalTier.normal;

  bool get isCriticalThermal =>
      autoBatteryThermalGuardEnabled && tier == BrowserThermalTier.critical;

  BrowserThermalGuardState copyWith({
    NanoThermalStatus? thermalStatus,
    BrowserThermalTier? tier,
    bool? autoBatteryThermalGuardEnabled,
    int? pausedTabsCount,
    int? evictedTabsCount,
  }) => BrowserThermalGuardState(
    thermalStatus: thermalStatus ?? this.thermalStatus,
    tier: tier ?? this.tier,
    autoBatteryThermalGuardEnabled:
        autoBatteryThermalGuardEnabled ?? this.autoBatteryThermalGuardEnabled,
    pausedTabsCount: pausedTabsCount ?? this.pausedTabsCount,
    evictedTabsCount: evictedTabsCount ?? this.evictedTabsCount,
  );
}

/// Presupuesto resuelto de energía para el registro de WebViews.
///
/// Calcula el límite máximo de keep-alives según la RAM física del teléfono,
/// la temperatura y la visibilidad actual del navegador, pausando siempre las
/// pestañas inactivas cuando la protección está activa (incluso si el OEM no
/// reporta eventos térmicos en Android).
({int maxKeepAlives, bool pauseInactive, String? activeId})
_resolveBrowserPowerBudget({
  required bool guardOn,
  required bool effectiveHot,
  required bool criticalHot,
  required bool dataOrAudio,
  required bool appInBackground,
  required bool browserVisible,
  required String? requestedActiveId,
}) {
  final tier = NanoDevicePerformanceTier.instance;
  final baseCap = guardOn
      ? tier.maxBrowserKeepAlives
      : BrowserWebViewRegistry.maxActiveKeepAlives;
  final thermalCap = criticalHot
      ? 1
      : (effectiveHot ? 2 : (guardOn && dataOrAudio ? 2 : baseCap));
  final desktop = !kIsWeb &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
  final visibilityCap = (!browserVisible || appInBackground) && tier.isLowRam
      ? 1
      : thermalCap;
  final maxKeepAlives = desktop
      ? BrowserWebViewRegistry.maxActiveKeepAlives
      : math.min(baseCap, visibilityCap);
  // La pestaña solicitada sigue protegida aunque el navegador esté oculto:
  // antes se ponía `null` y la LRU podía expulsar justo la que usabas.
  final activeId = requestedActiveId;
  return (
    maxKeepAlives: maxKeepAlives,
    // Pausa pestañas inactivas sin audio ni mensajería en vivo para cortar CPU/calor en segundo plano.
    pauseInactive: guardOn,
    activeId: activeId,
  );
}

/// Resuelve el nivel térmico usando `DeviceMetrics` cuando Android OEM reporta `none`.
Future<BrowserThermalTier> _resolveSensorThermalTier(
  BrowserThermalGuardState state,
) async {
  if (!state.autoBatteryThermalGuardEnabled ||
      kIsWeb ||
      !Platform.isAndroid ||
      state.thermalStatus != NanoThermalStatus.none) {
    return state.tier;
  }
  final metrics = await DeviceMetrics.fetch();
  return BrowserThermalTier.fromTemperatureC(
    metrics.cpuTempC,
    current: state.tier,
  );
}

/// Sincroniza `__nanoSetThermalEco` en pestañas vivas: cuando el navegador está
/// oculto o en segundo plano y hay música activa, activa eco de vídeo (`tiny`)
/// para ahorrar hasta 80% de CPU de decodificación sin interrumpir el audio.
Future<void> _syncControllersThermalEco({
  required BrowserWebViewRegistry registry,
  required String? activeTabId,
  required bool effectiveHot,
  required bool browserHidden,
}) async {
  final controllers = registry.activeControllers;
  for (final entry in controllers.entries) {
    final isMedia = registry.isTabMediaActive?.call(entry.key) ?? false;
    final isActive = entry.key == activeTabId;
    if (!isActive && !isMedia) continue;
    // Solo aplicar CSS eco global cuando hay presión térmica real (>= 46 °C);
    // inyectar `* { animation-duration: .001ms }` al salir del navegador provocaba
    // recálculos de estilo y micro-cortes de audio en YouTube.
    final enableEco = effectiveHot;
    try {
      await entry.value.evaluateJavascript(
        source: 'window.__nanoSetThermalEco?.(${enableEco ? 'true' : 'false'});',
      );
      // Arma la ventana acotada anti-pausa (3.5 s, máx 2 intentos) sin forzar
      // llamadas redundantes a `play()` ni tormentas de `requestAudioFocus()`.
      if (browserHidden && isMedia) {
        await entry.value.evaluateJavascript(
          source: 'window.__nanoMediaBridge?.markBackground?.();',
        );
      }
    } catch (_) {}
  }
}

/// Aplica el modo de rendimiento Android y restaura el modo anterior al enfriarse.
extension _BrowserThermalEngine on BrowserThermalGuardNotifier {
  Future<void> _syncAndroidEco(bool effectiveHot) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final engine = NanoPerformanceEngine.instance;
    if (effectiveHot && !_ecoModeApplied) {
      _previousMode = await engine.getMode();
      await engine.setMode(NanoPerformanceMode.eco);
      _ecoModeApplied = true;
    } else if (!effectiveHot && _ecoModeApplied) {
      await engine.setMode(_previousMode ?? NanoPerformanceMode.balanced);
      _ecoModeApplied = false;
    }
  }
}
