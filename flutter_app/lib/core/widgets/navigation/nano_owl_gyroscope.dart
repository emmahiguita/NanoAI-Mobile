import 'dart:async';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';

import '../../services/ios_resource_optimizer.dart';

/// Servicio singleton con conteo de referencias para leer el giroscopio/gravedad
/// nativo (`com.nanoai/owl_gyroscope`) solo cuando algún rostro Nano es visible.
///
/// Calibra automáticamente la inclinación cómoda de agarre (`_baseline`) y aplica
/// amortiguación exponencial + zona muerta para que la mirada y la luz líquida 3D
/// respondan al inclinar el teléfono sin temblores ni consumo en segundo plano.
class NanoOwlGyroscope {
  NanoOwlGyroscope._();
  static final NanoOwlGyroscope instance = NanoOwlGyroscope._();

  static const _channel = EventChannel('com.nanoai/owl_gyroscope');

  StreamSubscription<dynamic>? _sub;
  int _listeners = 0;
  Offset? _baseline;
  Offset _tilt = Offset.zero;

  /// Vector normalizado [-1, 1] de inclinación relativa al ángulo de agarre.
  Offset get tilt => _tilt;

  /// Activa la suscripción nativa en Android e iOS mientras exista un rostro visible y no haya modo eco.
  void acquire() {
    _listeners++;
    final isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (_listeners > 1 || !isMobile || IosResourceOptimizer.instance.isEcoMode) {
      return;
    }
    try {
      _sub = _channel.receiveBroadcastStream().listen(
        _onEvent,
        onError: (_) => _tilt = Offset.zero,
      );
    } catch (_) {
      _tilt = Offset.zero;
    }
  }

  /// Libera la suscripción en cuanto ningún rostro esté activo en pantalla.
  void release() {
    if (_listeners > 0) _listeners--;
    if (_listeners > 0) return;
    _sub?.cancel();
    _sub = null;
    _baseline = null;
    _tilt = Offset.zero;
  }

  void _onEvent(dynamic raw) {
    if (raw is! List || raw.length < 2) return;
    final gx = (raw[0] as num).toDouble();
    final gy = (raw[1] as num).toDouble();
    final sample = Offset(gx, gy);
    final base = _baseline ??= sample;
    // Adapta muy lento la postura base para conservar inclinaciones intencionales.
    _baseline = Offset.lerp(base, sample, 0.006)!;
    final rel = Offset(
      ((sample.dx - _baseline!.dx) * 1.65).clamp(-1.0, 1.0),
      ((sample.dy - _baseline!.dy) * 1.65).clamp(-1.0, 1.0),
    );
    // Zona muerta limpia (0.14) para ignorar temblores naturales de la mano.
    final filtered = rel.distance < 0.14 ? Offset.zero : rel;
    _tilt = Offset.lerp(_tilt, filtered, 0.18)!;
  }
}
