import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../performance/nano_device_performance_tier.dart';

part 'nano_plasma_owl_geometry.part.dart';
part 'nano_plasma_owl_painters.part.dart';
part 'nano_plasma_owl_view.part.dart';

/// Motor visual `Nano Plasma Motion Engine`: membrana viscosa + plasma GLSL +
/// partículas de contorno + rostro original protegido (ojos y pico sin estirar).
///
/// QUÉ HACE:
/// - Aplica física masa-resorte amortiguada y deformación de área conservada (4.5 %)
///   exclusivamente al plumaje y al plasma, dejando `poseAsset` intacto al frente.
/// - Libera `FragmentShader` en `dispose`, aplica `cacheWidth` a ambas texturas y
///   detiene el `Ticker` en reposo en Android ≤ 8.5 GB para mantener `0.0 % CPU`.
class NanoPlasmaOwl extends StatefulWidget {
  const NanoPlasmaOwl({
    super.key,
    required this.poseAsset,
    required this.featherAsset,
    this.size = 46,
    this.enabled = true,
    this.reduceMotion = false,
    this.enableGestures = true,
    this.onTap,
    this.onSwipe,
  });

  final String poseAsset;
  final String featherAsset;
  final double size;
  final bool enabled;
  final bool reduceMotion;
  final bool enableGestures;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onSwipe;

  @override
  State<NanoPlasmaOwl> createState() => NanoPlasmaOwlState();
}

class NanoPlasmaOwlState extends State<NanoPlasmaOwl>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final _phys = _NanoPlasmaPhysics();
  ui.FragmentShader? _shader;
  bool _foreground = true;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/nano_plasma_owl.frag',
      );
      if (!mounted) return;
      setState(() => _shader = program.fragmentShader());
    } catch (_) {
      // Fallback limpio sin shader si el dispositivo no soporta RuntimeEffect.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant NanoPlasmaOwl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  void _syncAnimation() {
    final accessible = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _reduced = widget.reduceMotion || accessible;
    final allowIdle =
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop;
    final shouldRun = widget.enabled &&
        _foreground &&
        !_reduced &&
        (allowIdle || _phys.hasMotion);
    if (shouldRun && !_ticker.isActive) {
      _phys.previousTime = null;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  /// Dispara rebote, estiramiento direccional y opcionalmente partículas de borde.
  void react({
    Offset direction = const Offset(0, -1),
    double intensity = 0.65,
    bool disintegrate = false,
  }) {
    if (!widget.enabled || _reduced) return;
    final power = intensity.clamp(0.0, 1.0).toDouble();
    final dir = direction.distance > 0.001
        ? direction / direction.distance
        : Offset.zero;
    _phys.target = dir * power;
    _phys.hold = 0.14;
    _phys.energy = math.max(_phys.energy, power);
    _phys.bounceVel += power * 0.75;
    if (disintegrate) _phys.burst = 1.0;
    _syncAnimation();
    if (mounted) setState(() {});
  }

  void _tick(Duration elapsed) {
    final allowIdle =
        NanoDevicePerformanceTier.instance.allowIdleContinuousOwlLoop;
    final shouldPaint = _phys.step(
      elapsed.inMicroseconds / 1000000.0,
      allowIdle: allowIdle,
    );
    if (!_phys.hasMotion && !allowIdle) _ticker.stop();
    if (shouldPaint && mounted) setState(() {});
  }

  void _panStart(DragStartDetails details) {
    _phys.beginDrag();
    _syncAnimation();
  }

  void _panUpdate(DragUpdateDetails details) {
    _phys.updateDrag(details.delta, widget.size);
    _syncAnimation();
  }

  void _panEnd(DragEndDetails details) {
    final swipe = _phys.endDrag(
      details.velocity.pixelsPerSecond.distance,
      widget.size,
    );
    if (swipe != null) widget.onSwipe?.call(swipe);
    _syncAnimation();
  }

  @override
  Widget build(BuildContext context) => _buildNanoPlasmaOwlView(
    context: context,
    widget: widget,
    shader: _shader,
    position: _phys.pos,
    energy: _phys.energy,
    time: _phys.time,
    bounce: _phys.bounce,
    burst: _phys.burst,
    reduced: _reduced,
    onTap: () {
      react(intensity: 0.42);
      widget.onTap?.call();
    },
    onPanStart: _panStart,
    onPanUpdate: _panUpdate,
    onPanEnd: _panEnd,
    onPanCancel: () {
      _phys.dragging = false;
      _phys.target = Offset.zero;
    },
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }
}
