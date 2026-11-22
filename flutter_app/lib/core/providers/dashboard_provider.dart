import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../performance/nano_device_performance_tier.dart';
import '../services/device_metrics.dart';
import '../services/runtime_engine.dart';
import 'chat_provider.dart';

// ================================================================
// Dashboard State
// ================================================================

class DashboardState {
  final double ramFreeGb,
      ramTotalGb,
      ramProgress,
      tempC,
      tempProgress,
      batteryPct,
      tpsValue,
      tpsProgress;
  final double storageTotalGb, storageFreeGb, storageProgress;
  final bool isCharging;
  final int cpuCores;
  final bool isLive; // true = connected to real device
  final EnginePhase enginePhase; // fase real del motor nanortime

  const DashboardState({
    this.ramFreeGb = 0,
    this.ramTotalGb = 0,
    this.ramProgress = 0,
    this.tempC = 0,
    this.tempProgress = 0,
    this.batteryPct = -1,
    this.tpsValue = 0,
    this.tpsProgress = 0,
    this.storageTotalGb = 0,
    this.storageFreeGb = 0,
    this.storageProgress = 0,
    this.isCharging = false,
    this.cpuCores = 0,
    this.isLive = false,
    this.enginePhase = EnginePhase.idle,
  });

  /// Value equality: prevents StateNotifier from notifying watchers when
  /// polled metrics haven't actually changed.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DashboardState &&
          ramFreeGb == other.ramFreeGb &&
          ramTotalGb == other.ramTotalGb &&
          ramProgress == other.ramProgress &&
          tempC == other.tempC &&
          tempProgress == other.tempProgress &&
          batteryPct == other.batteryPct &&
          tpsValue == other.tpsValue &&
          tpsProgress == other.tpsProgress &&
          storageTotalGb == other.storageTotalGb &&
          storageFreeGb == other.storageFreeGb &&
          storageProgress == other.storageProgress &&
          isCharging == other.isCharging &&
          cpuCores == other.cpuCores &&
          isLive == other.isLive &&
          enginePhase == other.enginePhase;

  @override
  int get hashCode => Object.hash(
    ramFreeGb,
    ramTotalGb,
    ramProgress,
    tempC,
    tempProgress,
    batteryPct,
    tpsValue,
    tpsProgress,
    storageTotalGb,
    storageFreeGb,
    storageProgress,
    isCharging,
    cpuCores,
    isLive,
    enginePhase,
  );
}

// ================================================================
// Dashboard Notifier
// ================================================================

class DashboardNotifier extends StateNotifier<DashboardState>
    with WidgetsBindingObserver {
  Timer? _timer;
  final Ref _ref;
  bool _foreground = true;

  DashboardNotifier(this._ref) : super(const DashboardState()) {
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (_foreground) _startPolling();
  }

  /// Test-only: emits a fixed state without timers or IO.
  @visibleForTesting
  DashboardNotifier.fixed(Ref ref, super.initial) : _ref = ref;

  /// Inicia el sondeo periódico con una cadencia adaptada al perfil de RAM
  /// para reducir lecturas nativas y reconstrucciones innecesarias en gama baja.
  void _startPolling() {
    _timer?.cancel();
    _fetch();
    _timer = Timer.periodic(
      NanoDevicePerformanceTier.instance.dashboardPollInterval,
      (_) => _fetch(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _foreground) return;
    _foreground = active;
    if (active) {
      _startPolling();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    final d = await DeviceMetrics.fetch();
    // TPS real del motor: lo reporta ChatNotifier tras cada generación.
    final liveTps = _ref.read(chatProvider).liveTps;
    // Fase real del motor: la posee RuntimeEngineNotifier (único dueño).
    final enginePhase = _ref.read(runtimeEngineProvider).phase;
    state = DashboardState(
      ramFreeGb: d.ramAvailableGb,
      ramTotalGb: d.ramTotalGb,
      ramProgress: d.ramProgress,
      tempC: d.cpuTempC ?? 0,
      tempProgress: d.cpuTempC != null ? d.cpuTempC! / 90.0 : 0,
      batteryPct: d.batteryPct,
      isCharging: d.isCharging,
      tpsValue: liveTps ?? 0,
      tpsProgress: liveTps != null ? (liveTps / 40.0).clamp(0.0, 1.0) : 0,
      storageTotalGb: d.storageTotalGb,
      storageFreeGb: d.storageFreeGb,
      storageProgress: d.storageProgress,
      cpuCores: d.cpuCores,
      isLive: d.ramTotalMb > 0,
      enginePhase: enginePhase,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

/// Provider con liberación automática (`autoDispose`): detiene el sondeo de
/// métricas nativas (RAM/CPU/batería) en cuanto el usuario sale del Dashboard,
/// evitando consumo innecesario de CPU e I/O en Chat, Mensajería o Terminal.
final dashboardProvider =
    StateNotifierProvider.autoDispose<DashboardNotifier, DashboardState>(
      (ref) => DashboardNotifier(ref),
    );
