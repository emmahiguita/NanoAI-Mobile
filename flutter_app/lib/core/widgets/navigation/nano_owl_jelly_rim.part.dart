part of 'nano_navigation_owl_face.dart';

/// Resorte viscoelástico subamortiguado ("Soft-Body Jelly / Squash & Stretch").
///
/// QUÉ HACE: suaviza la energía de movimiento de la membrana con inercia real:
/// al arrastrar se estira, al soltar rebota más allá del reposo (se encoge) y
/// se asienta como gelatina. Valores negativos producen el encogimiento.
/// POR QUÉ: un estiramiento instantáneo se ve "pegado"; la inercia lo hace vivo.
/// COSTE: 4 multiplicaciones por sub-paso, sin asignaciones de memoria.
class _OwlJellySpring {
  double value = 0, _vel = 0, _lastT = -1;

  /// Integra el resorte (k=190, c=13 → ratio 0.47) con sub-pasos ≤ 8 ms.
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

/// Borde "Frosted Liquid Glass" opaco + línea blanda de plasma luminoso.
///
/// QUÉ HACE: reemplaza la segunda pasada del FragmentShader por 3 trazos
/// vectoriales baratos que se deforman junto con la membrana (van dentro del
/// mismo `Transform`): halo de plasma difuso, banda de vidrio esmerilado opaca
/// y filo especular nítido que gira lentamente.
/// POR QUÉ: un shader a pantalla completa por cuadro compite con el decodificador
/// de vídeo del WebView; estos trazos cuestan una fracción en GPU.
class _OwlPlasmaRimPainter extends CustomPainter {
  const _OwlPlasmaRimPainter({
    required this.phase,
    required this.energy,
    required this.dark,
    required this.glow,
  });

  final double phase, energy;
  final bool dark, glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.47;
    final e = energy.clamp(0.0, 1.0).toDouble();
    final pulse = 0.5 + 0.5 * math.sin(phase * 1.4);
    final rect = Rect.fromCircle(center: c, radius: r);

    // 1. Halo blando luminoso sin MaskFilter.blur (evita crear FBOs offscreen en Skia OpenGL).
    if (glow) {
      canvas.drawCircle(
        c,
        r * 1.02,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * (0.18 + 0.08 * e)
          ..color = const Color(0xFFF4F0FF).withValues(
            alpha: (dark ? 0.14 : 0.11) + 0.06 * pulse + 0.14 * e,
          ),
      );
    }

    // 2. Banda de vidrio líquido esmerilado sobre el filo (0 MaskFilter.blur).
    canvas.drawCircle(
      c,
      r * 0.955,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.085
        ..shader = SweepGradient(
          transform: GradientRotation(-phase * 0.35),
          colors: [
            Colors.white.withValues(alpha: 0.78),
            const Color(0xFFE9E3F7).withValues(alpha: 0.52),
            Colors.white.withValues(alpha: 0.70),
            const Color(0xFFDDE9FA).withValues(alpha: 0.48),
            Colors.white.withValues(alpha: 0.78),
          ],
        ).createShader(rect),
    );

    // 3. Filo especular nítido de plasma que gira (línea luminosa fina).
    canvas.drawCircle(
      c,
      r * 0.995,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9 + 0.5 * e
        ..shader = SweepGradient(
          transform: GradientRotation(phase * 0.6),
          colors: [
            Colors.white.withValues(alpha: 0.95),
            const Color(0xFFCFC2F2).withValues(alpha: 0.35 + 0.3 * pulse),
            const Color(0xFFBFE3FF).withValues(alpha: 0.75),
            Colors.white.withValues(alpha: 0.30),
            Colors.white.withValues(alpha: 0.95),
          ],
        ).createShader(rect),
    );

    // 4. Brillo superior del vidrio (luz cenital).
    canvas.drawArc(
      rect.deflate(r * 0.09),
      math.pi * 1.10,
      math.pi * 0.42,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.05
        ..color = Colors.white.withValues(alpha: 0.55 + 0.2 * e),
    );
  }

  @override
  bool shouldRepaint(covariant _OwlPlasmaRimPainter old) =>
      old.phase != phase ||
      old.energy != energy ||
      old.dark != dark ||
      old.glow != glow;
}
