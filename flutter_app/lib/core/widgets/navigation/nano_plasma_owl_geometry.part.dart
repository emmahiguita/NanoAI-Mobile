part of 'nano_plasma_owl.dart';

/// Estado físico mutable encapsulado para mantener `nano_plasma_owl.dart` limpio (< 199 líneas).
class _NanoPlasmaPhysics {
  Offset pos = Offset.zero;
  Offset vel = Offset.zero;
  Offset target = Offset.zero;
  Offset drag = Offset.zero;
  double time = 0;
  double? previousTime;
  double lastPaint = 0;
  double hold = 0;
  double energy = 0;
  double bounce = 0;
  double bounceVel = 0;
  double burst = 0;
  bool dragging = false;

  bool get hasMotion =>
      dragging ||
      hold > 0 ||
      energy > 0.01 ||
      burst > 0.01 ||
      bounce.abs() > 0.002 ||
      vel.distance > 0.025;

  /// Avanza la simulación masa-resorte (semi-implicit Euler con substeps ≤ 8 ms).
  /// Devuelve `true` si el widget debe repintar este fotograma.
  bool step(double now, {required bool allowIdle}) {
    if (previousTime == null) {
      previousTime = now;
      return false;
    }
    final dt = (now - previousTime!).clamp(0.001, 0.033).toDouble();
    previousTime = now;
    time += dt;
    if (!dragging) {
      hold = math.max(0.0, hold - dt);
      if (hold <= 0) target = Offset.zero;
    }
    final steps = math.max(1, (dt / 0.008).ceil());
    final h = dt / steps;
    for (var i = 0; i < steps; i++) {
      final acc = (target - pos) * 165.0 - vel * 24.0;
      vel += acc * h;
      pos += vel * h;
      bounceVel += (-210.0 * bounce - 22.0 * bounceVel) * h;
      bounce += bounceVel * h;
    }
    energy = math.max(pos.distance.clamp(0.0, 1.0).toDouble(), energy - dt * 1.9);
    burst = math.max(0.0, burst - dt * 1.7);
    if (!hasMotion) {
      if (!allowIdle) {
        pos = Offset.zero;
        vel = Offset.zero;
        bounce = 0;
        bounceVel = 0;
        return true;
      }
      if (time - lastPaint < 1 / 15) return false;
    }
    lastPaint = time;
    return true;
  }

  void beginDrag() {
    dragging = true;
    drag = Offset.zero;
    target = Offset.zero;
  }

  void updateDrag(Offset delta, double size) {
    drag += delta;
    target = Offset(
      (drag.dx / size).clamp(-1.0, 1.0).toDouble(),
      (drag.dy / size).clamp(-1.0, 1.0).toDouble(),
    );
    energy = math.max(energy, target.distance.clamp(0.0, 1.0).toDouble());
  }

  /// Finaliza el arrastre y devuelve el vector de swipe normalizado si superó el umbral.
  Offset? endDrag(double speed, double size) {
    dragging = false;
    target = Offset.zero;
    bounceVel += math.min(speed / 1700.0, 1.0) * 0.65;
    if (speed > 900) burst = 1.0;
    final swipe = drag.distance >= size * 0.20 ? drag / drag.distance : null;
    drag = Offset.zero;
    return swipe;
  }
}

/// Curva de respiración orgánica de 4.8 s (inhalación, pausa breve, exhalación).
double _nanoPlasmaBreathing(double time) {
  final phase = (time % 4.8) / 4.8;
  if (phase < 0.34) return math.sin(phase / 0.34 * math.pi / 2);
  if (phase < 0.40) return 1.0;
  if (phase < 0.86) return math.cos((phase - 0.40) / 0.46 * math.pi / 2);
  return 0.0;
}

/// Genera el contorno viscoso de 80 segmentos con estiramiento elástico vivo (19 %),
/// cola viscosa trasera y conservación aproximada de área sin tocar el rostro frontal.
Path _nanoPlasmaBlobPath(
  Size size,
  Offset direction,
  double energy,
  double time,
  double bounce,
  double breathing,
) {
  const segments = 80;
  final center = Offset(size.width / 2, size.height / 2);
  final e = energy.clamp(0.0, 1.0).toDouble();
  final b = bounce.clamp(-0.05, 0.07).toDouble();
  final radius = size.shortestSide * (0.41 + 0.006 * breathing + 0.26 * b);
  final axis = direction.distance > 0.001
      ? direction / direction.distance
      : const Offset(1, 0);
  final stretch = 1.0 + 0.19 * e;

  final path = Path();
  for (var i = 0; i < segments; i++) {
    final a = 2 * math.pi * i / segments;
    final unit = Offset(math.cos(a), math.sin(a));
    final parallel = unit.dx * axis.dx + unit.dy * axis.dy;
    final along = axis * parallel;
    final across = unit - along;
    final transformed = along * stretch + across / stretch;
    final tail = parallel < 0
        ? 0.085 * e * math.pow(-parallel, 2.2).toDouble()
        : 0.025 * e * parallel;
    final wobble = e *
        (0.015 * math.sin(3 * a + time * 2.8) +
            0.008 * math.cos(5 * a - time * 2.0));
    final pt = center + transformed * (radius * (1.0 + wobble + tail));
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  return path..close();
}

/// Recorta la textura real de plumaje usando el contorno viscoso de la membrana.
class _NanoPlasmaBlobClipper extends CustomClipper<Path> {
  const _NanoPlasmaBlobClipper({
    required this.direction,
    required this.energy,
    required this.time,
    required this.bounce,
    required this.breathing,
  });

  final Offset direction;
  final double energy;
  final double time;
  final double bounce;
  final double breathing;

  @override
  Path getClip(Size size) =>
      _nanoPlasmaBlobPath(size, direction, energy, time, bounce, breathing);

  @override
  bool shouldReclip(covariant _NanoPlasmaBlobClipper old) =>
      direction != old.direction ||
      energy != old.energy ||
      time != old.time ||
      bounce != old.bounce ||
      breathing != old.breathing;
}
