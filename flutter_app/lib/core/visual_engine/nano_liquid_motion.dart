import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../performance/nano_device_performance_tier.dart';

part 'nano_liquid_blob_path.part.dart';
part 'nano_liquid_painters.part.dart';
part 'nano_liquid_view.part.dart';

/// Motor físico modular `Nano Liquid Motion Engine` para el personaje de Nano.
///
/// QUÉ HACE:
/// - Separa la **membrana orgánica exterior** (plumaje real recortado + plasma GLSL +
///   partículas) del **rostro estable** (ojos azul galaxia, pico y anillos nunca se estiran).
/// - Implementa los 6 comportamientos: Elastic Bounce, Viscoelastic Morphing, Liquid Squash
///   & Stretch, Plasma Flow, Particle Dissolve y Organic Breathing.
/// - CÓMO PROTEGE CPU/RAM: En Android ≤ 8.5 GB detiene automáticamente el `Ticker` cuando
///   la física queda en reposo (`0.0 % CPU` inactivo) y aplica `cacheWidth` a las texturas.
class NanoLiquidMotion extends StatefulWidget {
  const NanoLiquidMotion({
    super.key,
    required this.poseAsset,
    required this.featherAsset,
    this.size = 56,
    this.enabled = true,
    this.plasma = true,
    this.reduceMotion = false,
    this.enableGestures = true,
    this.onTap,
    this.onSwipeUp,
    this.onSwipeDown,
    this.onSwipeLeft,
    this.onSwipeRight,
  });

  final String poseAsset;
  final String featherAsset;
  final double size;
  final bool enabled;
  final bool plasma;
  final bool reduceMotion;
  final bool enableGestures;
  final VoidCallback? onTap;
  final VoidCallback? onSwipeUp;
  final VoidCallback? onSwipeDown;
  final VoidCallback? onSwipeLeft;
  final VoidCallback? onSwipeRight;

  @override
  State<NanoLiquidMotion> createState() => NanoLiquidMotionState();
}

class NanoLiquidMotionState extends State<NanoLiquidMotion>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _rng = math.Random();
  final List<_NanoParticle> _particles = <_NanoParticle>[];

  Duration _lastElapsed = Duration.zero;
  double _time = 0.0;
  double _lastIdlePaint = 0.0;
  Offset _drag = Offset.zero;
  Offset _vel = Offset.zero;
  double _bounce = 0.0;
  double _bounceVel = 0.0;
  bool _dragging = false;

  bool get _isActive =>
      _dragging ||
      _drag.distanceSquared > 0.0002 ||
      _vel.distanceSquared > 0.0004 ||
      _bounce.abs() > 0.002 ||
      _bounceVel.abs() > 0.004 ||
      _particles.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _loadSharedNanoPlasma().then((_) {
      if (mounted) setState(() {});
    });
    if (_shouldKeepIdleLoop) _ensureTickerRunning();
  }

  bool get _shouldKeepIdleLoop =>
      widget.enabled &&
      !widget.reduceMotion &&
      NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop;

  void _ensureTickerRunning() {
    if (!widget.enabled || widget.reduceMotion) return;
    if (!_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  /// Dispara un impulso elástico, estiramiento direccional y opcionalmente partículas.
  void react({
    Offset impulse = Offset.zero,
    double bounce = 0.85,
    bool dissolve = false,
  }) {
    if (!widget.enabled || widget.reduceMotion) return;
    _vel += impulse;
    _bounceVel += bounce * 8.5;
    if (dissolve) {
      _spawnNanoParticles(out: _particles, rng: _rng, size: widget.size, count: 14);
    }
    _ensureTickerRunning();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.001, 0.033);
    _lastElapsed = elapsed;
    _time += dt;
    if (!_dragging) {
      final step = _stepNanoDragSpring(_drag, _vel, dt);
      _drag = step.pos;
      _vel = step.vel;
    }
    _bounceVel += (-190.0 * _bounce - 15.0 * _bounceVel) * dt;
    _bounce += _bounceVel * dt;
    _stepNanoParticles(_particles, dt);
    if (!_isActive) {
      _drag = Offset.zero;
      _vel = Offset.zero;
      _bounce = 0.0;
      _bounceVel = 0.0;
      if (!_shouldKeepIdleLoop) {
        _ticker.stop();
        if (mounted) setState(() {});
        return;
      }
      if (_time - _lastIdlePaint < 1 / 15) return;
      _lastIdlePaint = _time;
    }
    if (mounted) setState(() {});
  }

  void _handlePanEnd(DragEndDetails details) {
    _dragging = false;
    if (_dispatchNanoSwipe(widget, details.velocity.pixelsPerSecond)) {
      _spawnNanoParticles(out: _particles, rng: _rng, size: widget.size, count: 10);
    }
    _ensureTickerRunning();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = _buildNanoLiquidStack(
      widget: widget,
      plasmaProgram: _sharedNanoPlasma,
      time: _time,
      drag: _drag,
      vel: _vel,
      bounce: _bounce,
      particles: _particles,
      context: context,
    );
    return _wrapNanoLiquidGestures(
      widget: widget,
      child: body,
      onTap: () {
        react(bounce: 0.9, dissolve: true);
        widget.onTap?.call();
      },
      onPanStart: () {
        _dragging = true;
        _ensureTickerRunning();
      },
      onPanUpdate: (d) {
        final next =
            _drag + Offset(d.delta.dx / widget.size, d.delta.dy / widget.size);
        _drag = next.distance > 1.0 ? next / next.distance : next;
        _ensureTickerRunning();
      },
      onPanEnd: _handlePanEnd,
      onPanCancel: () => _dragging = false,
    );
  }
}
