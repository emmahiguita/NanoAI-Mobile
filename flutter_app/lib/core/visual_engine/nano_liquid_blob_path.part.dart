part of 'nano_liquid_motion.dart';

/// Partícula ligera de desintegración/recomposición que brota del borde de la membrana.
class _NanoParticle {
  _NanoParticle({
    required this.pos,
    required this.vel,
    required this.radius,
    required this.life,
  });

  Offset pos;
  Offset vel;
  double radius;
  double life;
}

/// Genera partículas radiales en el borde de la membrana para el efecto Particle Dissolve.
void _spawnNanoParticles({
  required List<_NanoParticle> out,
  required math.Random rng,
  required double size,
  required int count,
}) {
  final r = size * 0.44;
  final center = Offset(size * 0.5, size * 0.5);
  for (var i = 0; i < count; i++) {
    final a = rng.nextDouble() * math.pi * 2.0;
    final speed = 18.0 + rng.nextDouble() * 34.0;
    out.add(
      _NanoParticle(
        pos: center + Offset(math.cos(a) * r, math.sin(a) * r),
        vel: Offset(math.cos(a) * speed, math.sin(a) * speed),
        radius: (size * 0.032).clamp(1.6, 4.4),
        life: 1.0,
      ),
    );
  }
}

/// Avanza la posición, fricción y vida de las partículas activas en un paso `dt`.
void _stepNanoParticles(List<_NanoParticle> particles, double dt) {
  for (var i = particles.length - 1; i >= 0; i--) {
    final p = particles[i];
    p.pos += p.vel * dt;
    p.vel *= 0.94;
    p.life -= dt * 1.85;
    if (p.life <= 0) particles.removeAt(i);
  }
}

/// Integra un paso de resorte amortiguado 2D (k=160, d=14) para el retorno elástico.
({Offset pos, Offset vel}) _stepNanoDragSpring(
  Offset pos,
  Offset vel,
  double dt,
) {
  final ax = -160.0 * pos.dx - 14.0 * vel.dx;
  final ay = -160.0 * pos.dy - 14.0 * vel.dy;
  final nextVel = Offset(vel.dx + ax * dt, vel.dy + ay * dt);
  return (
    pos: Offset(pos.dx + nextVel.dx * dt, pos.dy + nextVel.dy * dt),
    vel: nextVel,
  );
}

/// Construye el contorno orgánico de la membrana exterior de plumaje sin deformar el rostro.
///
/// QUÉ HACE:
/// - Genera una curva cerrada suave (40 muestras cúbicas aproximadas por polígono denso)
///   con conservación relativa de área (`stretch` <= 7.5%), ondulación viscoelástica
///   y respiración orgánica sutil (0.6%).
/// - CÓMO SE CONECTA: Lo comparten [_NanoBlobClipper], [_NanoShadowPainter],
///   [_NanoPlasmaPainter] y [_NanoRimPainter] para garantizar coincidencia óptica 1:1.
Path _nanoBlobPath({
  required Size size,
  required double time,
  required double energy,
  required Offset direction,
  required double bounce,
  required bool reduceMotion,
}) {
  final cx = size.width * 0.5;
  final cy = size.height * 0.5;
  final baseR = math.min(size.width, size.height) * 0.455;
  final e = reduceMotion ? 0.0 : energy.clamp(0.0, 1.0);
  final breathe = reduceMotion ? 0.0 : math.sin(time * 2.1) * 0.006;
  final angle = direction.distanceSquared > 0.0004
      ? math.atan2(direction.dy, direction.dx)
      : 0.0;

  // Estiramiento controlado con conservación aproximada de área.
  final stretch = 1.0 + 0.068 * e + bounce * 0.032;
  final invStretch = 1.0 / math.max(0.85, stretch);

  const steps = 40;
  final path = Path();
  for (var i = 0; i <= steps; i++) {
    final t = (i / steps) * math.pi * 2.0;
    final rel = t - angle;
    final cosR = math.cos(rel);
    final sinR = math.sin(rel);
    final ellipse = 1.0 /
        math.sqrt(
          (cosR * cosR) / (stretch * stretch) +
              (sinR * sinR) / (invStretch * invStretch),
        );
    final lobe = e > 0.005
        ? math.sin(rel * 3.0 - time * 6.5) * (0.012 * e) +
              math.cos(rel * 2.0 + time * 4.2) * (0.008 * e)
        : 0.0;
    final r = baseR * (1.0 + breathe + lobe) * ellipse;
    final x = cx + math.cos(t) * r;
    final y = cy + math.sin(t) * r;
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
  }
  path.close();
  return path;
}

/// Recorta la textura real de plumaje exactamente con el contorno de la membrana.
class _NanoBlobClipper extends CustomClipper<Path> {
  const _NanoBlobClipper({
    required this.time,
    required this.energy,
    required this.direction,
    required this.bounce,
    required this.reduceMotion,
  });

  final double time;
  final double energy;
  final Offset direction;
  final double bounce;
  final bool reduceMotion;

  @override
  Path getClip(Size size) => _nanoBlobPath(
    size: size,
    time: time,
    energy: energy,
    direction: direction,
    bounce: bounce,
    reduceMotion: reduceMotion,
  );

  @override
  bool shouldReclip(covariant _NanoBlobClipper old) =>
      old.time != time ||
      old.energy != energy ||
      old.direction != direction ||
      old.bounce != bounce ||
      old.reduceMotion != reduceMotion;
}
