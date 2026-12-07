import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../platform/desktop_rust_bindings.dart';
import '../services/ios_resource_optimizer.dart';

/// Nivel de capacidad real de hardware para adaptar la UI sin configuración manual.
enum NanoDeviceTier { ultraLow, low, mid, high }

/// Detector automático de perfil de RAM para mantener fluidez de 2–3 GB hasta 16+ GB.
///
/// - QUÉ HACE: Lee `MemTotal` desde `/proc/meminfo` (con fallback a `com.nanoai/device_metrics`)
///   una sola vez al arrancar y expone presupuestos de caché, blur, animaciones y WebViews.
/// - CÓMO SE CONECTA: `main` y `NanoPlatformApp` lo inicializan al inicio; los widgets y
///   `MemoryGuardState` leen sus límites de forma síncrona sin latencia.
/// - POR QUÉ: Honra "Cero configuración, máxima adaptación" en gama ultra baja, baja, media y alta.
class NanoDevicePerformanceTier {
  NanoDevicePerformanceTier._();
  static final NanoDevicePerformanceTier instance = NanoDevicePerformanceTier._();

  NanoDeviceTier _tier = NanoDeviceTier.mid;
  double _totalRamGb = 0;
  bool _initialized = false;

  NanoDeviceTier get tier => _tier;
  double get totalRamGb => _totalRamGb;
  /// Verdadero en equipos de 1–1.8 GB RAM donde el SO deja < 350 MB libres.
  bool get isExtremeLowRam => _totalRamGb > 0 && _totalRamGb <= 1.8;
  bool get isUltraLowRam => _tier == NanoDeviceTier.ultraLow;
  bool get isLowRam =>
      _tier == NanoDeviceTier.ultraLow || _tier == NanoDeviceTier.low;
  bool get isMidRam => _tier == NanoDeviceTier.mid;
  bool get isHighRam => _tier == NanoDeviceTier.high;

  /// Desactiva `BackdropFilter` costoso en gama baja/ultra baja o bajo presión térmica iOS.
  bool get allowGlassBackdropBlur =>
      !isLowRam && !IosResourceOptimizer.instance.isThermalThrottled;

  /// En el dock flotante (sobre WebViews/listas), evita blur costoso en gama baja o modo eco iOS.
  bool get allowDockBackdropBlur {
    if (!kIsWeb && Platform.isIOS) {
      return !isLowRam && !IosResourceOptimizer.instance.isEcoMode;
    }
    return !Platform.isAndroid || _tier == NanoDeviceTier.high;
  }

  /// Máximo de sigma para `BackdropFilter` en tarjetas `GlassSurface`.
  double get maxGlassBlurSigma => switch (_tier) {
    NanoDeviceTier.ultraLow || NanoDeviceTier.low => 0.0,
    NanoDeviceTier.mid => 10.0,
    NanoDeviceTier.high => 16.0,
  };

  /// Desactiva el `setState` de inclinación 3D en `onPointerMove` para scroll fluido.
  bool get allowGlassPointerTilt =>
      _tier == NanoDeviceTier.high && !IosResourceOptimizer.instance.isEcoMode;

  /// Evita el bucle infinito a 60/120 FPS en reposo del búho/dock en gama baja, media o modo eco iOS.
  bool get allowIdleContinuousOwlLoop =>
      _tier == NanoDeviceTier.high && !IosResourceOptimizer.instance.isEcoMode;

  /// Evita ráfagas de 12 `precacheImage` en el arranque en equipos con poca RAM.
  bool get allowEagerOwlPrecache => _tier == NanoDeviceTier.high;

  /// Límite de pestañas WebView mantenidas vivas simultáneamente en memoria.
  /// Se subió para no expulsar (y recargar) pestañas al alternar: antes 1-2.
  int get maxBrowserKeepAlives => switch (_tier) {
    NanoDeviceTier.ultraLow => 1,
    NanoDeviceTier.low => 2,
    NanoDeviceTier.mid => 3,
    NanoDeviceTier.high => 5,
  };

  /// Ancho de captura de miniaturas del navegador adaptado a la RAM real.
  double get browserThumbnailWidth => switch (_tier) {
    NanoDeviceTier.ultraLow => 300.0,
    NanoDeviceTier.low => 360.0,
    NanoDeviceTier.mid => 540.0,
    NanoDeviceTier.high => 720.0,
  };

  /// Máximo de miniaturas JPEG retenidas en RAM; 0 en <= 1.8 GB evita picos de readback GPU.
  int get maxCachedTabThumbnails => isExtremeLowRam
      ? 0
      : switch (_tier) {
          NanoDeviceTier.ultraLow => 1,
          NanoDeviceTier.low => 2,
          NanoDeviceTier.mid => 4,
          NanoDeviceTier.high => 6,
        };

  /// Intervalo de sondeo de métricas del panel adaptado al hardware.
  Duration get dashboardPollInterval => isExtremeLowRam
      ? const Duration(seconds: 15)
      : switch (_tier) {
          NanoDeviceTier.ultraLow => const Duration(seconds: 10),
          NanoDeviceTier.low => const Duration(seconds: 8),
          NanoDeviceTier.mid => const Duration(seconds: 5),
          NanoDeviceTier.high => const Duration(seconds: 3),
        };

  /// Presupuesto de `PaintingBinding.instance.imageCache` en bytes.
  int get imageCacheMaxBytes => isExtremeLowRam
      ? 6 << 20
      : switch (_tier) {
          NanoDeviceTier.ultraLow => 10 << 20,
          NanoDeviceTier.low => 16 << 20,
          NanoDeviceTier.mid => 24 << 20,
          NanoDeviceTier.high => 40 << 20,
        };

  int get imageCacheMaxCount => isExtremeLowRam
      ? 24
      : switch (_tier) {
          NanoDeviceTier.ultraLow => 40,
          NanoDeviceTier.low => 60,
          NanoDeviceTier.mid => 100,
          NanoDeviceTier.high => 140,
        };

  /// Guía visual no bloqueante de ajuste entre RAM del modelo y RAM física del equipo.
  String? ramFitLabel(double modelRamGb) {
    if (_totalRamGb <= 0 || modelRamGb <= 0) return null;
    if (isExtremeLowRam && modelRamGb >= 0.4) return 'Usar API';
    final ratio = modelRamGb / _totalRamGb;
    if (ratio <= 0.42) return 'Óptimo';
    if (ratio <= 0.68) return 'Ajustado';
    return 'Exigente';
  }

  /// Detecta RAM física real de forma asíncrona y aplica el presupuesto de caché.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (!kIsWeb && Platform.isAndroid) {
      _totalRamGb = await _readAndroidTotalRamGb();
      if (_totalRamGb <= 0) _totalRamGb = await _readChannelTotalRamGb();
      _tier = switch (_totalRamGb) {
        > 0 && <= 3.2 => NanoDeviceTier.ultraLow,
        > 3.2 && <= 4.5 => NanoDeviceTier.low,
        > 4.5 && <= 8.5 => NanoDeviceTier.mid,
        > 8.5 => NanoDeviceTier.high,
        _ => NanoDeviceTier.low,
      };
    } else if (!kIsWeb && Platform.isIOS) {
      _totalRamGb = await _readChannelTotalRamGb();
      _tier = switch (_totalRamGb) {
        > 0 && <= 2.5 => NanoDeviceTier.ultraLow,
        > 2.5 && <= 3.5 => NanoDeviceTier.low,
        > 3.5 && <= 5.5 => NanoDeviceTier.mid,
        > 5.5 => NanoDeviceTier.high,
        _ => NanoDeviceTier.mid,
      };
    } else if (!kIsWeb &&
        (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      if (Platform.isWindows) {
        try {
          final metrics = await DesktopRustBindings.metricsJson();
          final mb = (metrics['ramTotalMb'] as num?)?.toDouble() ?? 0;
          if (mb > 0) _totalRamGb = mb / 1024.0;
        } catch (e) { debugPrint('[NanoDeviceTier] metrics error: $e'); }
      }
      _tier = NanoDeviceTier.high;
    } else {
      _tier = NanoDeviceTier.mid;
    }
    applyImageCacheBudget();
  }

  /// Aplica el límite de caché de imágenes acorde al perfil detectado.
  void applyImageCacheBudget() {
    PaintingBinding.instance.imageCache
      ..maximumSizeBytes = imageCacheMaxBytes
      ..maximumSize = imageCacheMaxCount;
  }

  Future<double> _readChannelTotalRamGb() async {
    try {
      final map = await const MethodChannel('com.nanoai/device_metrics').invokeMapMethod<String, dynamic>('getMetrics');
      final mb = (map?['ramTotalMb'] as num?)?.toDouble() ?? 0;
      return mb > 0 ? mb / 1024.0 : 0;
    } catch (e) {
      debugPrint('[NanoDevicePerformanceTier] channel RAM check unavailable: $e');
      return 0;
    }
  }

  Future<double> _readAndroidTotalRamGb() async {
    try {
      final text = await File('/proc/meminfo').readAsString();
      final match = RegExp(r'MemTotal:\s+(\d+)\s+kB').firstMatch(text);
      if (match == null) return 0;
      return (double.tryParse(match.group(1)!) ?? 0) / (1024.0 * 1024.0);
    } catch (e) {
      debugPrint('[NanoDevicePerformanceTier] /proc/meminfo unavailable: $e');
      return 0;
    }
  }
}
