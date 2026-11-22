part of 'nano_plasma_owl.dart';

/// Dibuja la sombra suave y el volumen base perlado del contorno viscoso.
class _NanoPlasmaShadow extends CustomPainter {
  const _NanoPlasmaShadow(this.clipper);

  final _NanoPlasmaBlobClipper clipper;

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);
    canvas.drawShadow(
      path,
      const Color(0x554F4568),
      size.width * 0.035,
      false,
    );
    canvas.drawPath(path, Paint()..color = const Color(0xFFF1ECF3));
  }

  @override
  bool shouldRepaint(covariant _NanoPlasmaShadow old) =>
      clipper.shouldReclip(old.clipper);
}

/// Renderiza el shader GLSL `shaders/nano_plasma_owl.frag` reutilizando una única
/// instancia de `FragmentShader` para evitar asignaciones GPU por fotograma.
class _NanoPlasmaShaderPainter extends CustomPainter {
  const _NanoPlasmaShaderPainter({
    required this.clipper,
    required this.shader,
    required this.time,
    required this.energy,
    required this.burst,
  });

  final _NanoPlasmaBlobClipper clipper;
  final ui.FragmentShader shader;
  final double time;
  final double energy;
  final double burst;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, energy)
      ..setFloat(4, burst);
    canvas.save();
    canvas.clipPath(clipper.getClip(size));
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NanoPlasmaShaderPainter old) =>
      time != old.time ||
      energy != old.energy ||
      burst != old.burst ||
      shader != old.shader;
}

/// Dibuja el borde perlado iridiscente y las 20 partículas radiales de desintegración.
class _NanoPlasmaEdgeParticles extends CustomPainter {
  const _NanoPlasmaEdgeParticles({
    required this.clipper,
    required this.time,
    required this.burst,
    required this.energy,
  });

  final _NanoPlasmaBlobClipper clipper;
  final double time;
  final double burst;
  final double energy;

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..shader = SweepGradient(
        transform: GradientRotation(time * 0.25),
        colors: const [
          Color(0x55FFF9FF),
          Color(0x22C8B2EF),
          Color(0x88FFFFFF),
          Color(0x33B9D6FF),
          Color(0x55FFF9FF),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, outline);

    if (burst <= 0.01) return;
    final progress = 1.0 - burst;
    final center = (Offset.zero & size).center;
    final alpha = (burst * burst * 0.62).clamp(0.0, 0.62).toDouble();
    final particlePaint = Paint()
      ..color = Color.fromRGBO(247, 238, 255, alpha);

    for (var i = 0; i < 20; i++) {
      final a = i * math.pi * 2 / 20;
      final travel = size.shortestSide * (0.15 + 0.045 * (i % 4));
      final r = size.shortestSide * 0.415 + travel * progress;
      final point = center + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawCircle(
        point,
        size.shortestSide * (0.005 + 0.002 * (i % 3)),
        particlePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NanoPlasmaEdgeParticles old) =>
      time != old.time || burst != old.burst || energy != old.energy;
}
