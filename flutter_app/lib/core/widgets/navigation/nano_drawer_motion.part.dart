part of 'nano_drawer_content_inset.dart';

/// Comparte el progreso visual entre la página, el telón y el panel lateral.
class NanoDrawerMotionScope extends InheritedWidget {
  const NanoDrawerMotionScope({
    super.key,
    required this.progress,
    required this.side,
    required super.child,
  });

  final Animation<double> progress;
  final Animation<double> side;

  /// Lee el reloj que controla el ancho visible del panel en el viewport.
  static Animation<double> progressOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NanoDrawerMotionScope>()
          ?.progress ??
      kAlwaysCompleteAnimation;

  /// Comparte la interpolación izquierda-derecha con el panel y la página.
  static Animation<double> sideOf(
    BuildContext context, {
    required bool onRight,
  }) =>
      context
          .dependOnInheritedWidgetOfExactType<NanoDrawerMotionScope>()
          ?.side ??
      (onRight ? kAlwaysCompleteAnimation : kAlwaysDismissedAnimation);

  @override
  bool updateShouldNotify(NanoDrawerMotionScope oldWidget) =>
      progress != oldWidget.progress || side != oldWidget.side;
}

/// Conserva montada la superficie durante el cierre. El proveedor controla la navegación.
class _NanoDrawerMotion extends StatefulWidget {
  const _NanoDrawerMotion({
    required this.open,
    required this.available,
    required this.onRight,
    required this.builder,
  });

  final bool open, available, onRight;
  final Widget Function(
    Animation<double> progress,
    Animation<double> side,
    bool visible,
  )
  builder;

  @override
  State<_NanoDrawerMotion> createState() => _NanoDrawerMotionState();
}

class _NanoDrawerMotionState extends State<_NanoDrawerMotion>
    with TickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_atBoundary);
  late final AnimationController _side = AnimationController(
    vsync: this,
    value: widget.onRight ? 1 : 0,
    duration: NanoMotionDurations.hero,
  );
  bool _reduced = false;

  /// Alinea todas las capas al instante cuando cambia Reducir movimiento.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _syncSide();
    _syncTarget();
  }

  /// Conserva posición y velocidad al interrumpir o invertir la transición.
  @override
  void didUpdateWidget(covariant _NanoDrawerMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onRight != oldWidget.onRight) _syncSide();
    if (widget.open != oldWidget.open ||
        widget.available != oldWidget.available) {
      _syncTarget();
    }
  }

  /// Anima el borde sin sobreimpulso para no desalinear el panel respecto al borde real.
  void _syncSide() {
    final end = widget.onRight ? 1.0 : 0.0;
    if (_reduced || _motion.isDismissed) {
      _side.value = end;
    } else {
      _side.animateTo(
        end,
        duration: NanoMotionDurations.navigation,
        curve: NanoMotionCurves.emphasized,
      );
    }
  }

  /// Comparte una simulación entre las capas y garantiza asentamiento exacto en 0.0 o 1.0.
  /// Evita que `tolerance.distance` deje `_motion.value = 0.004` (`!isDismissed` eterno).
  void _syncTarget() {
    final end = widget.open && widget.available ? 1.0 : 0.0;
    final start = _motion.value;
    if (_reduced || !widget.available || (start - end).abs() < 0.001) {
      if (_motion.value != end) _motion.value = end;
      return;
    }
    final spring = SpringSimulation(
      NanoSprings.drawer,
      start,
      end,
      _motion.velocity,
      tolerance: const Tolerance(distance: .003, velocity: .05),
      snapToEnd: true,
    );
    final ticker = widget.open
        ? _motion.animateWith(spring)
        : _motion.animateBackWith(spring);
    ticker.whenCompleteOrCancel(() {
      if (!mounted) return;
      final desired = widget.open && widget.available ? 1.0 : 0.0;
      if (!_motion.isAnimating && (_motion.value - desired).abs() <= 0.02) {
        _motion.value = desired;
        if (desired == 0.0) setState(() {});
      }
    });
  }

  /// Al terminar la salida recupera la cabecera sin reconstruir por cada tick.
  void _atBoundary(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.open && mounted) {
      setState(() {});
    }
  }

  /// Libera el reloj compartido si desaparece el viewport.
  @override
  void dispose() {
    _motion.dispose();
    _side.dispose();
    super.dispose();
  }

  /// Pasa el mismo progreso a composición y pintura del drawer.
  @override
  Widget build(BuildContext context) => widget.builder(
    _motion,
    _side,
    widget.available && (widget.open || !_motion.isDismissed),
  );
}
