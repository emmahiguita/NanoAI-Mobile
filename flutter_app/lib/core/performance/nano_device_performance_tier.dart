import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../services/ios_resource_optimizer.dart';

/// Nivel de capacidad real de hardware para adaptar la UI sin configuración manual.
enum NanoDeviceTier { low, mid, high }

/// Detector automático de perfil de RAM para mantener 60 FPS en gama baja (≤ 4 GB).
///
/// - QUÉ HACE: Lee `MemTotal` desde `/proc/meminfo` en Android una sola vez al arrancar
///   y expone presupuestos de caché de imágenes, desenfoque (`BackdropFilter`),
///   animaciones continuas del dock y límite LRU de WebViews.
/// - CÓMO SE CONECTA: `NanoPlatformApp` lo inicializa al inicio; `GlassSurface`,
///   `NanoNavBarContainer`, `NanoNavigationOwlFace`, `BrowserThermalGuardNotifier`
///   y `DashboardNotifier` leen sus límites de forma síncrona sin latencia.
/// - POR QUÉ: Honra el pilar "Cero configuración, máxima adaptación" evitando que un
///   celular de 4 GB ejecute blur `sigma=30`, 2 shaders a 60 FPS y 8 WebViews vivas.
class NanoDevicePerformanceTier {
  NanoDevicePerformanceTier._();
  static final NanoDevicePerformanceTier instance = NanoDevicePerformanceTier._();

  NanoDeviceTier _tier = NanoDeviceTier.mid;
  double _totalRamGb = 0;
  bool _initialized = false;

  NanoDeviceTier get tier => _tier;
  double get totalRamGb => _totalRamGb;
  bool get isLowRam => _tier == NanoDeviceTier.low;
  bool get isMidRam => _tier == NanoDeviceTier.mid;
  bool get isHighRam => _tier == NanoDeviceTier.high;

  /// Desactiva `BackdropFilter` costoso en gama baja o bajo presión térmica en iOS.
  bool get allowGlassBackdropBlur =>
      _tier != NanoDeviceTier.low &&
      !IosResourceOptimizer.instance.isThermalThrottled;

  /// En el dock flotante (sobre WebViews/listas), evita blur costoso en gama baja o modo eco iOS.
  bool get allowDockBackdropBlur {
    if (!kIsWeb && Platform.isIOS) {
      return _tier != NanoDeviceTier.low &&
          !IosResourceOptimizer.instance.isEcoMode;
    }
    return !Platform.isAndroid || _tier == NanoDeviceTier.high;
  }

  /// Máximo de sigma para `BackdropFilter` en tarjetas `GlassSurface`.
  double get maxGlassBlurSigma => switch (_tier) {
    NanoDeviceTier.low => 0.0,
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
  /// En Android ≤ 8.5 GB limita a 1 WebView activo (las pestañas con audio en
  /// segundo plano siempre quedan protegidas por `isTabMediaActive` en LRU).
  int get maxBrowserKeepAlives => switch (_tier) {
    NanoDeviceTier.low => 1,
    NanoDeviceTier.mid => 1,
    NanoDeviceTier.high => 2,
  };

  /// Ancho de captura de miniaturas del navegador adaptado a la RAM real
  /// (en 4 GB reduce 4x el tamaño de readback y el consumo en _tabScreenshots).
  double get browserThumbnailWidth => switch (_tier) {
    NanoDeviceTier.low => 360.0,
    NanoDeviceTier.mid => 540.0,
    NanoDeviceTier.high => 720.0,
  };

  /// Máximo de miniaturas JPEG retenidas en RAM para el carrusel de pestañas.
  int get maxCachedTabThumbnails => switch (_tier) {
    NanoDeviceTier.low => 2,
    NanoDeviceTier.mid => 4,
    NanoDeviceTier.high => 6,
  };

  /// Intervalo de sondeo de métricas del panel adaptado al hardware.
  Duration get dashboardPollInterval => switch (_tier) {
    NanoDeviceTier.low => const Duration(seconds: 8),
    NanoDeviceTier.mid => const Duration(seconds: 5),
    NanoDeviceTier.high => const Duration(seconds: 3),
  };

  /// Presupuesto de `PaintingBinding.instance.imageCache` en bytes.
  int get imageCacheMaxBytes => switch (_tier) {
    NanoDeviceTier.low => 16 << 20,
    NanoDeviceTier.mid => 24 << 20,
    NanoDeviceTier.high => 40 << 20,
  };

  int get imageCacheMaxCount => switch (_tier) {
    NanoDeviceTier.low => 60,
    NanoDeviceTier.mid => 100,
    NanoDeviceTier.high => 140,
  };

  /// Detecta RAM física real de forma asíncrona y aplica el presupuesto de caché.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    if (!kIsWeb && Platform.isAndroid) {
      _totalRamGb = await _readAndroidTotalRamGb();
      if (_totalRamGb > 0 && _totalRamGb <= 4.5) {
        _tier = NanoDeviceTier.low;
      } else if (_totalRamGb > 0 && _totalRamGb <= 8.5) {
        _tier = NanoDeviceTier.mid;
      } else if (_totalRamGb > 8.5) {
        _tier = NanoDeviceTier.high;
      }
    } else if (!kIsWeb && Platform.isIOS) {
      _totalRamGb = await _readIosTotalRamGb();
      // Umbrales calibrados para memoria unificada de iPhone/iPad (3 GB a 8+ GB).
      if (_totalRamGb > 0 && _totalRamGb <= 3.5) {
        _tier = NanoDeviceTier.low;
      } else if (_totalRamGb > 0 && _totalRamGb <= 5.5) {
        _tier = NanoDeviceTier.mid;
      } else if (_totalRamGb > 5.5) {
        _tier = NanoDeviceTier.high;
      }
    } else {
      _tier = NanoDeviceTier.mid;
    }
    applyImageCacheBudget();
  }

  /// Aplica el límite de caché de imágenes acorde al perfil detectado.
  void applyImageCacheBudget() {
    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSizeBytes = imageCacheMaxBytes;
    cache.maximumSize = imageCacheMaxCount;
  }

  Future<double> _readIosTotalRamGb() async {
    try {
      const channel = MethodChannel('com.nanoai/device_metrics');
      final map = await channel.invokeMapMethod<String, dynamic>('getMetrics');
      final mb = (map?['ramTotalMb'] as num?)?.toDouble() ?? 0;
      return mb > 0 ? mb / 1024.0 : 0;
    } catch (error) {
      debugPrint('[NanoDevicePerformanceTier] iOS RAM check unavailable: $error');
      return 0;
    }
  }

  Future<double> _readAndroidTotalRamGb() async {
    try {
      final text = await File('/proc/meminfo').readAsString();
      final match = RegExp(r'MemTotal:\s+(\d+)\s+kB').firstMatch(text);
      if (match == null) return 0;
      final kb = double.tryParse(match.group(1)!) ?? 0;
      return kb / (1024.0 * 1024.0);
    } catch (error) {
      debugPrint('[NanoDevicePerformanceTier] /proc/meminfo unavailable: $error');
      return 0;
    }
  }
}
