part of 'nano_liquid_motion.dart';

ui.FragmentProgram? _sharedNanoPlasma;
Future<ui.FragmentProgram?>? _sharedNanoPlasmaFuture;

/// Carga y cachea una sola vez el shader `shaders/nano_plasma.frag`.
Future<ui.FragmentProgram?> _loadSharedNanoPlasma() {
  if (_sharedNanoPlasma != null) return Future.value(_sharedNanoPlasma);
  return _sharedNanoPlasmaFuture ??= ui.FragmentProgram.fromAsset(
    'shaders/nano_plasma.frag',
  ).then<ui.FragmentProgram?>((p) => _sharedNanoPlasma = p).catchError((_) => null);
}

/// Dibuja una sombra suave sincronizada con el contorno orgánico de la membrana.
class _NanoShadowPainter extends CustomPainter {
  const _NanoShadowPainter({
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
  void paint(Canvas canvas, Size size) {
    final path = _nanoBlobPath(
      size: size,
      time: time,
      energy: energy,
      direction: direction,
      bounce: bounce,
      reduceMotion: reduceMotion,
    );
    canvas.save();
    canvas.translate(0, size.height * 0.04);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NanoShadowPainter old) =>
      old.time != time ||
      old.energy != energy ||
      old.direction != direction ||
      old.bounce != bounce;
}

/// Dibuja corrientes de plasma luminoso con `shaders/nano_plasma.frag` sobre la membrana.
class _NanoPlasmaPainter extends CustomPainter {
  const _NanoPlasmaPainter({
    required this.program,
    required this.time,
    required this.energy,
    required this.direction,
    required this.bounce,
    required this.reduceMotion,
  });

  final ui.FragmentProgram? program;
  final double time;
  final double energy;
  final Offset direction;
  final double bounce;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final prog = program;
    if (prog == null) return;
    final path = _nanoBlobPath(
      size: size,
      time: time,
      energy: energy,
      direction: direction,
      bounce: bounce,
      reduceMotion: reduceMotion,
    );
    final shader = prog.fragmentShader();
    try {
      shader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, time)
        ..setFloat(3, energy.clamp(0.0, 1.0))
        ..setFloat(4, direction.dx.clamp(-1.0, 1.0))
        ..setFloat(5, direction.dy.clamp(-1.0, 1.0))
        ..setFloat(6, (energy + bounce.abs()).clamp(0.0, 1.0));
      canvas.drawPath(path, Paint()..shader = shader);
    } finally {
      shader.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _NanoPlasmaPainter old) =>
      old.program != program ||
      old.time != time ||
      old.energy != energy ||
      old.direction != direction ||
      old.bounce != bounce;
}

/// Dibuja el bisel perla especular y las partículas de desintegración alrededor de la membrana.
class _NanoRimPainter extends CustomPainter {
  const _NanoRimPainter({
    required this.time,
    required this.energy,
    required this.direction,
    required this.bounce,
    required this.reduceMotion,
    required this.particles,
  });

  final double time;
  final double energy;
  final Offset direction;
  final double bounce;
  final bool reduceMotion;
  final List<_NanoParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _nanoBlobPath(
      size: size,
      time: time,
      energy: energy,
      direction: direction,
      bounce: bounce,
      reduceMotion: reduceMotion,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.42 + 0.28 * energy),
    );
    if (particles.isEmpty) return;
    final pPaint = Paint()..style = PaintingStyle.fill;
    for (final p in particles) {
      final alpha = p.life.clamp(0.0, 1.0) * 0.85;
      if (alpha <= 0.01) continue;
      pPaint.color = const Color(0xFFD8F0FF).withValues(alpha: alpha);
      canvas.drawCircle(p.pos, p.radius * p.life, pPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NanoRimPainter old) =>
      old.time != time ||
      old.energy != energy ||
      old.direction != direction ||
      old.bounce != bounce ||
      old.particles.isNotEmpty ||
      particles.isNotEmpty;
}
