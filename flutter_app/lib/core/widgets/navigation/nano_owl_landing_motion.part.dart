part of 'nano_owl_flight.dart';

/// Convierte la velocidad en mirada y amplitud para el arrastre y el vuelo.
Offset _owlMovementLook(Offset velocity) {
  final speed = velocity.distance;
  if (speed < 12) return Offset.zero;
  final amplitude = math.sqrt((speed - 12) / 460).clamp(0.0, 1.0);
  return velocity * (amplitude / speed);
}

/// Persigue una geometría móvil conservando su posición y velocidad entre cuadros.
class _OwlLandingMotion {
  _OwlLandingMotion(this.bounds, this._releaseVelocity);

  Rect bounds;
  final Offset _releaseVelocity;
  Offset velocity = Offset.zero;
  Offset _sizeVelocity = Offset.zero;
  bool _started = false;

  /// Aplica el impulso de salida una vez y redirige el resorte sin reiniciarlo.
  void advance(Rect target, double dt) {
    final toTarget = target.center - bounds.center;
    if (!_started) {
      _started = true;
      if (toTarget.distance > .2) {
        final axis = toTarget / toTarget.distance;
        final towardTarget =
            _releaseVelocity.dx * axis.dx + _releaseVelocity.dy * axis.dy;
        velocity =
            axis *
            towardTarget.clamp(0.0, math.min(1250.0, toTarget.distance * 18));
      }
    }
    final (center, speed) = _dampedStep(
      bounds.center,
      velocity,
      target.center,
      dt,
    );
    final (extent, extentSpeed) = _dampedStep(
      Offset(bounds.width, bounds.height),
      _sizeVelocity,
      Offset(target.width, target.height),
      dt,
    );
    bounds = Rect.fromCenter(
      center: center,
      width: extent.dx,
      height: extent.dy,
    );
    velocity = speed;
    _sizeVelocity = extentSpeed;
  }

  /// Integra el resorte amortiguado directamente en segundos, al ritmo del panel.
  (Offset, Offset) _dampedStep(
    Offset from,
    Offset speed,
    Offset to,
    double dt,
  ) {
    const stiffness = 24.0;
    final distance = from - to;
    final residual = speed + distance * stiffness;
    final decay = math.exp(-stiffness * dt);
    return (
      to + (distance + residual * dt) * decay,
      (speed - residual * (stiffness * dt)) * decay,
    );
  }
}
