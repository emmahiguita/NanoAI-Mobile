// business_library_3d_controller.dart
//
// QUÉ HACE:
// Controlador de física 3D inercial para el escenario Libro 3D (`BusinessLibrary3dStage`):
// gestiona rotación 360° en eje Y (`yaw`), inclinación suave en eje X (`pitch`) y volteo
// animado entre Cara A (portada 3D) y Cara B (lectura/edición del documento).
//
// CÓMO FUNCIONA:
// - Usa un único `Ticker` con decaimiento exponencial independiente de FPS (`exp(-damping * dt)`)
//   para que la inercia sea idéntica en pantallas de 60 Hz, 90 Hz y 120 Hz.
// - Detiene el `Ticker` automáticamente al alcanzar reposo (`_minVelocity`) y lo libera en `dispose()`.
//
// POR QUÉ:
// Mantiene la matemática 3D desacoplada de la UI, libre de fugas de recursos y < 199 líneas.

import 'dart:math' as math;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Controla orientación 3D (`yaw`, `pitch`), inercia y volteo anverso/reverso.
class BusinessLibrary3dController extends ChangeNotifier {
  BusinessLibrary3dController({
    required TickerProvider vsync,
    bool startOnBack = false,
  }) : _yaw = startOnBack ? math.pi : 0.0 {
    _ticker = vsync.createTicker(_onTick);
  }

  static const double _maxPitch = 0.26; // ~15°
  static const double _damping = 5.5;
  static const double _minVelocity = 0.08;
  static const double _dragSensitivity = 0.0085;

  late final Ticker _ticker;
  Duration? _lastElapsed;
  double _yaw;
  double _pitch = 0.0;
  double _yawVelocity = 0.0;
  double? _targetYaw;

  double get yaw => _yaw;
  double get pitch => _pitch;

  /// Verdadero cuando se muestra la Cara A (portada del Libro 3D).
  bool get isFront => math.cos(_yaw) >= 0;

  /// Actualiza rotación e inclinación al arrastrar con el dedo.
  void onDragUpdate(Offset delta) {
    _targetYaw = null;
    _yawVelocity = 0.0;
    _yaw += delta.dx * _dragSensitivity;
    _pitch = (_pitch - delta.dy * (_dragSensitivity * 0.5)).clamp(-_maxPitch, _maxPitch);
    notifyListeners();
  }

  /// Aplica impulso inercial al soltar el dedo y regresa `pitch` a 0.
  void onDragEnd(double velocityX, {required bool reducedMotion}) {
    if (reducedMotion) {
      _pitch = 0.0;
      _yaw = isFront ? 0.0 : math.pi;
      notifyListeners();
      return;
    }
    _targetYaw = null;
    _yawVelocity = (velocityX * 0.0038).clamp(-14.0, 14.0);
    _startTicker();
  }

  /// Voltea suavemente entre Cara A (0 rad) y Cara B (pi rad).
  void flip({required bool reducedMotion}) {
    final nextTarget = isFront ? math.pi : 0.0;
    if (reducedMotion) {
      _stopTicker();
      _yaw = nextTarget;
      _pitch = 0.0;
      _yawVelocity = 0.0;
      _targetYaw = null;
      notifyListeners();
      return;
    }
    // Normaliza `_yaw` al rango [-pi, pi] para elegir el giro más corto.
    _yaw = math.atan2(math.sin(_yaw), math.cos(_yaw));
    _yawVelocity = 0.0;
    _targetYaw = nextTarget;
    _startTicker();
  }

  void _startTicker() {
    if (_ticker.isActive) return;
    _lastElapsed = null;
    _ticker.start();
  }

  void _stopTicker() {
    if (_ticker.isActive) _ticker.stop();
    _lastElapsed = null;
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;
    final dt = ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    if (dt <= 0) return;

    final decay = math.exp(-_damping * dt);
    _pitch *= decay;
    if (_pitch.abs() < 0.002) _pitch = 0.0;

    final target = _targetYaw;
    if (target != null) {
      final diff = target - _yaw;
      _yaw += diff * (1.0 - math.exp(-11.0 * dt));
      if (diff.abs() < 0.005 && _pitch == 0.0) {
        _yaw = target;
        _targetYaw = null;
        _stopTicker();
      }
      notifyListeners();
      return;
    }

    _yaw += _yawVelocity * dt;
    _yawVelocity *= decay;
    if (_yawVelocity.abs() < _minVelocity && _pitch == 0.0) {
      _yawVelocity = 0.0;
      _stopTicker();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTicker();
    _ticker.dispose();
    super.dispose();
  }
}
