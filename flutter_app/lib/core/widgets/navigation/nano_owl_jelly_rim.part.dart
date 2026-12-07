part of 'nano_navigation_owl_face.dart';

/// Resorte viscoelástico subamortiguado ("Soft-Body Jelly / Squash & Stretch").
///
/// QUÉ HACE: suaviza la energía de movimiento de la membrana con inercia real:
/// al arrastrar se estira, al soltar rebota más allá del reposo (se encoge) y
/// se asienta como gelatina. Valores negativos producen el encogimiento.
/// CÓMO FUNCIONA: integra `k=190, c=13` (ratio 0.47) con sub-pasos `<= 8 ms`.
/// POR QUÉ: un estiramiento instantáneo se ve rígido; la inercia lo hace orgánico
/// con coste mínimo (4 multiplicaciones por sub-paso, cero asignaciones).
class _OwlJellySpring {
  double value = 0, _vel = 0, _lastT = -1;

  /// Integra el resorte con sub-pasos acotados `<= 8 ms` respetando movimiento reducido.
  double step(double target, double t, bool reduced) {
    if (reduced) {
      value = 0;
      _vel = 0;
      _lastT = t;
      return 0;
    }
    final dt = _lastT < 0 ? 0.016 : (t - _lastT).clamp(0.0, 0.033).toDouble();
    _lastT = t;
    var rem = dt;
    while (rem > 0) {
      final h = math.min(rem, 0.008);
      _vel += (190.0 * (target - value) - 13.0 * _vel) * h;
      value += _vel * h;
      rem -= h;
    }
    value = value.clamp(-0.45, 1.25).toDouble();
    return value;
  }
}
