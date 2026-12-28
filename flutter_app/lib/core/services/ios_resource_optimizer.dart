import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../performance/nano_device_performance_tier.dart';

/// QUÉ HACE: Optimiza memoria, energía y temperatura en iOS y Android sin timers de fondo.
///
/// CÓMO FUNCIONA:
/// - Limita el presupuesto de caché de imágenes de Flutter (`24 MB` normal, `12 MB` en
///   ahorro de energía o presión térmica `serious`/`critical`).
/// - Responde a `didHaveMemoryPressure` y `AppLifecycleState.paused` liberando imágenes
///   vivas y purgando `URLCache` nativo vía `com.nanoai/device_metrics` (`trimMemory`).
///
/// POR QUÉ:
/// - Evita terminaciones Jetsam por RAM en iOS y reduce trabajo térmico/batería (< 115 líneas).
class IosResourceOptimizer with WidgetsBindingObserver {
  IosResourceOptimizer._();
  static final instance = IosResourceOptimizer._();

  static const _metricsChannel = MethodChannel('com.nanoai/device_metrics');
  static const int _normalImageCacheBytes = 24 * 1024 * 1024;
  static const int _ecoImageCacheBytes = 12 * 1024 * 1024;

  bool _attached = false;
  bool isEcoMode = false;
  bool isThermalThrottled = false;
  Timer? _thermalPollTimer;

  /// Notifica a shaders y overlays de vidrio cuando iOS entra en ahorro o presión térmica.
  final ValueNotifier<bool> ecoModeNotifier = ValueNotifier<bool>(false);

  void attach() {
    if (_attached) return;
    _attached = true;
    WidgetsBinding.instance.addObserver(this);
    _applyCacheBudget(eco: false);
    if (Platform.isIOS) {
      unawaited(_syncDeviceState());
      _startThermalPoll();
    }
  }

  void detach() {
    if (!_attached) return;
    _attached = false;
    _thermalPollTimer?.cancel();
    _thermalPollTimer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  void _startThermalPoll() {
    _thermalPollTimer?.cancel();
    // Sondeo ligero cada 25s solo en primer plano iOS para reaccionar a thermalState serious/critical.
    _thermalPollTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => unawaited(_syncDeviceState()),
    );
  }

  @override
  void didHaveMemoryPressure() {
    unawaited(trimAllCaches());
  }

  /// Conserva las texturas en caché al pausar en Android medio/alto para evitar
  /// re-decodificaciones al reanudar; solo purga en iOS, gama baja o modo eco.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _thermalPollTimer?.cancel();
      _thermalPollTimer = null;
      if (Platform.isIOS ||
          NanoDevicePerformanceTier.instance.isLowRam ||
          isEcoMode) {
        unawaited(trimAllCaches());
      }
    } else if (state == AppLifecycleState.resumed && Platform.isIOS) {
      unawaited(_syncDeviceState());
      _startThermalPoll();
    }
  }

  Future<void> trimAllCaches() async {
    try {
      final cache = PaintingBinding.instance.imageCache;
      cache.clearLiveImages();
      cache.clear();
      if (Platform.isIOS) {
        await _metricsChannel.invokeMethod<bool>('trimMemory');
      }
    } catch (_) {}
  }

  Future<void> _syncDeviceState() async {
    try {
      final raw = await _metricsChannel.invokeMapMethod<String, dynamic>(
        'getMetrics',
      );
      if (raw == null) return;
      final lowPower = raw['isLowPowerMode'] == true;
      final batteryPct = (raw['batteryPct'] as num?)?.toDouble() ?? -1.0;
      final isCharging = raw['isCharging'] == true;
      final thermal = (raw['thermalState'] as String? ?? '').toLowerCase();
      isThermalThrottled = thermal == 'serious' || thermal == 'critical';
      isEcoMode =
          lowPower || isThermalThrottled || (batteryPct >= 0 && batteryPct <= 20 && !isCharging);
      if (ecoModeNotifier.value != isEcoMode) ecoModeNotifier.value = isEcoMode;
      _applyCacheBudget(eco: isEcoMode);
    } catch (_) {}
  }

  /// Ajusta el límite de caché combinando modo ahorro con el perfil de RAM real.
  /// Evita que equipos Android de ≤ 4 GB excedan 16 MB al inicializar este observador.
  void _applyCacheBudget({required bool eco}) {
    final tier = NanoDevicePerformanceTier.instance;
    final cache = PaintingBinding.instance.imageCache;
    if (eco) {
      cache.maximumSizeBytes = math.min(_ecoImageCacheBytes, tier.imageCacheMaxBytes);
      cache.maximumSize = math.min(80, tier.imageCacheMaxCount);
    } else {
      cache.maximumSizeBytes = math.min(_normalImageCacheBytes, tier.imageCacheMaxBytes);
      cache.maximumSize = math.min(160, tier.imageCacheMaxCount);
    }
  }
}
