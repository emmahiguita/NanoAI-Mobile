part of 'nano_owl_flight.dart';

/// Mantiene la trayectoria al cambiar el tamaño o la posición del destino.
class _NanoOwlFlightView extends StatefulWidget {
  const _NanoOwlFlightView({required this.flight});
  final NanoOwlFlight flight;

  @override
  State<_NanoOwlFlightView> createState() => _NanoOwlFlightViewState();
}

class _NanoOwlFlightViewState extends State<_NanoOwlFlightView>
    with SingleTickerProviderStateMixin {
  late final Ticker _travel;
  _OwlLandingMotion? _motion;
  Rect? _lastTarget;
  Rect? _painted;
  Duration _previousTick = Duration.zero;
  double _opacity = 1;
  bool _reduced = false;

  /// Usa un único reloj, activo solo durante el vuelo o el retorno.
  @override
  void initState() {
    super.initState();
    _travel = createTicker(_trackDestination);
    widget.flight._landing.addListener(_startTravel);
    _startTravel();
  }

  /// Retiene la preferencia de movimiento sin volver a leer el árbol en cada cuadro.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = NanoMotion.reduceMotion(context);
  }

  /// Arranca en el último rectángulo del dedo, aunque el destino aún no exista.
  void _startTravel() {
    final flight = widget.flight;
    if (flight._landing.value == null || _motion != null) return;
    _motion = _OwlLandingMotion(flight._bounds.value, flight._velocity);
    _travel.start();
  }

  /// Avanza la física directamente en el tick del VSync (sin addPostFrameCallback
  /// que duplicaba la latencia a 32 ms / 30 FPS en dumpsys gfxinfo).
  void _trackDestination(Duration elapsed) {
    final dt = ((elapsed - _previousTick).inMicroseconds / 1e6).clamp(0.0, .06);
    _previousTick = elapsed;
    final flight = widget.flight;
    if (!mounted || flight._entry == null) return;
    final target =
        flight._owner._destination(flight._landing.value!, flight._overlay) ??
        _lastTarget;
    final motion = _motion!;
    final matched =
        target != null &&
        _near(target, _painted) &&
        _near(target, _lastTarget) &&
        motion.velocity.distance < 8;
    if (_reduced || matched) {
      _finish(landed: matched);
      return;
    }
    // Un drawer contextual puede no tener rostro. Acota espera máxima para no quedar fijo.
    final lateBy = elapsed - NanoMotionDurations.hero * 2;
    if (lateBy >= NanoMotionDurations.press) {
      _finish(landed: false);
      return;
    }
    final fade =
        (lateBy.inMicroseconds / NanoMotionDurations.press.inMicroseconds)
            .clamp(0.0, 1.0);
    setState(() {
      _lastTarget = target;
      _opacity = 1 - fade;
      if (target != null) motion.advance(target, dt);
    });
  }

  /// Confirma la entrega solo cuando centro y tamaño ya se pintaron en el destino.
  bool _near(Rect target, Rect? actual) =>
      actual != null &&
      (target.center - actual.center).distance < .22 &&
      (target.width - actual.width).abs() < .22 &&
      (target.height - actual.height).abs() < .22;

  /// Detiene el reloj antes de restaurar el control bajo el overlay.
  void _finish({required bool landed}) {
    _travel.stop();
    final flight = widget.flight;
    flight._owner._finish(flight, cancelled: flight._cancelled, landed: landed);
  }

  /// Libera el observador y el reloj al desmontar esta representación.
  @override
  void dispose() {
    widget.flight._landing.removeListener(_startTravel);
    _travel.dispose();
    super.dispose();
  }

  /// Dibuja la mirada del vuelo y mantiene la cara dentro del área segura.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Rect>(
    valueListenable: widget.flight._bounds,
    builder: (context, dragged, _) {
      final motion = _motion;
      final rect = widget.flight._owner._clampBoundsToViewport(
        widget.flight._overlay,
        motion?.bounds ?? dragged,
      );
      _painted = rect;
      // Usa Transform.translate + RepaintBoundary en lugar de Positioned.fromRect
      // para evitar relayout (needsLayout) del Overlay raíz en cada muestra táctil.
      return Positioned(
        left: 0,
        top: 0,
        width: rect.width,
        height: rect.height,
        child: Transform.translate(
          offset: rect.topLeft,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Opacity(
                opacity: _opacity,
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: NanoNavigationOwlFace(
                    size: rect.shortestSide,
                    brightness: widget.flight._brightness,
                    active: motion == null || motion.velocity.distance > 35,
                    pressed: motion == null,
                    motionLook: motion == null
                        ? null
                        : _owlMovementLook(motion.velocity),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
