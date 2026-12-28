import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/performance/nano_device_performance_tier.dart';
import '../../../core/performance/nano_performance_engine.dart';
import '../../../core/services/device_metrics.dart';
import '../../../core/services/ios_resource_optimizer.dart';
import '../infrastructure/browser_webview_resume_guard.dart';
import 'browser_network_policy_guard.dart';
import 'browser_privacy_shield_notifier.dart';
import 'browser_tab_notifier.dart';
import 'browser_webview_registry.dart';

part 'browser_thermal_guard_state.part.dart';

/// Coordina protección de batería y respuesta térmica real en Android (`PowerManager`).
///
/// QUÉ HACE:
/// - Escucha eventos térmicos del hardware y el ciclo de vida de la app para limitar
///   keep-alives LRU, pausar pestañas inactivas sin audio y activar ADPF `eco`.
/// - Inyecta en caliente `__nanoSetThermalEco` sin cortar música en segundo plano.
class BrowserThermalGuardNotifier extends StateNotifier<BrowserThermalGuardState>
    with WidgetsBindingObserver {
  static const _prefsKey = 'nano_browser_thermal_battery_guard';
  static bool currentThermalEco = false;
  static bool currentBatteryGuard = true;

  final Ref _ref;
  late final Future<SharedPreferences> _preferences;
  StreamSubscription<ThermalEvent>? _thermalSub;
  Future<void> _policyQueue = Future<void>.value();
  NanoPerformanceMode? _previousMode;
  bool _ecoModeApplied = false;
  bool _appInBackground = false;
  bool _browserVisible = true;

  /// Expone si alguna superficie del navegador (Inicio o `/browser`) está visible.
  bool get isBrowserVisible => _browserVisible;

  BrowserThermalGuardNotifier(this._ref)
      : super(const BrowserThermalGuardState()) {
    _preferences = SharedPreferences.getInstance();
    WidgetsBinding.instance.addObserver(this);
    _ref.read(browserWebViewRegistryProvider).tabUrlFor = _urlForTab;
    unawaited(_init());
  }

  String? _urlForTab(String id) {
    if (!mounted) return null;
    for (final tab in _ref.read(browserTabProvider).tabs) {
      if (tab.id == id) return tab.url;
    }
    return null;
  }

  Future<void> _init() async {
    final prefs = await _preferences;
    if (!mounted) return;
    final enabled = prefs.getBool(_prefsKey) ?? true;
    state = state.copyWith(autoBatteryThermalGuardEnabled: enabled);
    _syncSnapshots();
    if (!kIsWeb && Platform.isAndroid) {
      final initial = await NanoPerformanceEngine.instance.getThermalStatus();
      if (!mounted) return;
      _onThermalEvent(initial, applyNow: false);
      _thermalSub = NanoPerformanceEngine.instance.thermalEvents.listen(
        _onThermalEvent,
      );
    } else if (!kIsWeb && Platform.isIOS) {
      IosResourceOptimizer.instance.ecoModeNotifier.addListener(_onIosEcoChanged);
      _onIosEcoChanged(applyNow: false);
    }
    await enforcePolicy();
  }

  void _syncSnapshots() {
    currentThermalEco = state.isThermalEco;
    currentBatteryGuard = state.autoBatteryThermalGuardEnabled;
  }

  void _onIosEcoChanged({bool applyNow = true}) {
    if (!mounted) return;
    final opt = IosResourceOptimizer.instance;
    final s = opt.isThermalThrottled
        ? NanoThermalStatus.severe
        : (opt.isEcoMode ? NanoThermalStatus.moderate : NanoThermalStatus.none);
    _onThermalEvent(ThermalEvent(status: s, rawStatus: s.index, name: s.name, threadScale: opt.isThermalThrottled ? 0.5 : (opt.isEcoMode ? 0.75 : 1.0)), applyNow: applyNow);
  }

  void _onThermalEvent(ThermalEvent ev, {bool applyNow = true}) {
    if (!mounted) return;
    final nextTier = BrowserThermalTier.fromThermal(ev.status);
    if (ev.status == state.thermalStatus && nextTier == state.tier) return;
    state = state.copyWith(thermalStatus: ev.status, tier: nextTier);
    _syncSnapshots();
    if (applyNow) unawaited(enforcePolicy());
  }

  /// Activa o desactiva la protección automática de batería y temperatura.
  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(autoBatteryThermalGuardEnabled: enabled);
    _syncSnapshots();
    await (await _preferences).setBool(_prefsKey, enabled);
    await enforcePolicy();
  }

  /// Serializa la aplicación de política térmica, LRU y pausa de pestañas inactivas.
  Future<void> enforcePolicy({
    bool? browserVisible,
  }) {
    if (browserVisible != null) {
      _browserVisible = browserVisible;
    }
    _policyQueue = _policyQueue.then((_) async {
      try {
        await _runEnforcePolicy();
      } catch (error) {
        debugPrint('Nano Browser: error en política térmica (${error.runtimeType}).');
      }
    });
    return _policyQueue;
  }

  Future<void> _runEnforcePolicy() async {
    if (!mounted) return;
    final shield = _ref.read(browserPrivacyShieldProvider);
    final registry = _ref.read(browserWebViewRegistryProvider);

    final guardOn = state.autoBatteryThermalGuardEnabled;
    final sensorTier = await _resolveSensorThermalTier(state);
    if (!mounted) return;
    if (sensorTier != state.tier) state = state.copyWith(tier: sensorTier);
    final activeTab = _ref.read(browserTabProvider).activeTabId;
    final dataOrAudio = shield.dataSaverEnabled || shield.audioOnlyMusicEnabled;
    final effectiveHot = guardOn && state.tier != BrowserThermalTier.normal;
    final criticalHot = guardOn && state.tier == BrowserThermalTier.critical;
    _syncSnapshots();
    // Evita retener WIFI_MODE_FULL_LOW_LATENCY permanente: permite PSM del radio Wi-Fi durante música.
    unawaited(BrowserNetworkPolicyGuard.setWifiLowLatency(false));

    final budget = _resolveBrowserPowerBudget(
      guardOn: guardOn,
      effectiveHot: effectiveHot,
      criticalHot: criticalHot,
      dataOrAudio: dataOrAudio,
      appInBackground: _appInBackground,
      browserVisible: _browserVisible,
      requestedActiveId: activeTab,
    );

    final res = await registry.applyPowerPolicy(activeTabId: budget.activeId, maxKeepAlives: budget.maxKeepAlives, pauseInactive: budget.pauseInactive, allowPauseLiveMessaging: criticalHot);
    if (!mounted) return;
    state = state.copyWith(pausedTabsCount: res.paused, evictedTabsCount: state.evictedTabsCount + res.evicted);
    await _syncAndroidEco(effectiveHot);
    await _syncControllersThermalEco(registry: registry, activeTabId: activeTab, effectiveHot: effectiveHot, browserHidden: _appInBackground || !_browserVisible);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bg = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (state == AppLifecycleState.resumed && _browserVisible) {
      unawaited(BrowserWebViewResumeGuard.recoverActiveTab(
        registry: _ref.read(browserWebViewRegistryProvider),
        activeTabId: _ref.read(browserTabProvider).activeTabId,
      ));
    }
    if (bg == _appInBackground) return;
    _appInBackground = bg;
    unawaited(enforcePolicy());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb && Platform.isIOS) {
      IosResourceOptimizer.instance.ecoModeNotifier.removeListener(_onIosEcoChanged);
    }
    unawaited(_thermalSub?.cancel());
    if (_ecoModeApplied && !kIsWeb && Platform.isAndroid) {
      unawaited(NanoPerformanceEngine.instance.setMode(_previousMode ?? NanoPerformanceMode.balanced));
    }
    super.dispose();
  }
}

final browserThermalGuardProvider = StateNotifierProvider<BrowserThermalGuardNotifier, BrowserThermalGuardState>(
  (ref) => BrowserThermalGuardNotifier(ref),
);
