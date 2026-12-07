part of 'liquid_fluid_background.dart';

class _LiquidPainter extends CustomPainter {
  final double t;
  final NanoColors colors;
  final bool isDark;
  final double opacity;

  _LiquidPainter({
    required this.t,
    required this.colors,
    required this.isDark,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colors.bgTop, colors.bgMiddle, colors.bgBottom],
      ).createShader(rect);
    canvas.drawRect(rect, base);
    _paintPalette(canvas, size);
  }

  void _paintPalette(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final blobs = [
      _Blob(colors.primary, phase: 0.0, amp: 0.6, rad: 0.9),
      _Blob(colors.accentLavender, phase: 2.1, amp: 0.7, rad: 1.1),
      _Blob(colors.secondary, phase: 4.2, amp: 0.5, rad: 0.8),
    ];
    final glowAlpha = isDark ? 0.22 : 0.11;
    for (final b in blobs) {
      final center = _driftCenter(w, h, b, t);
      final r =
          math.min(w, h) *
          b.rad *
          (0.9 + 0.1 * math.sin(2 * math.pi * (t * 1.3 + b.phase)));
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            b.color.withValues(alpha: glowAlpha * opacity),
            b.color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, glow);
    }

    final sparkColor = isDark ? colors.primary : colors.secondary;
    final sparkAlpha = isDark ? 0.42 : 0.24;
    final sparkRatio = isDark ? 0.014 : 0.011;
    for (var i = 0; i < 7; i++) {
      _paintSpark(canvas, w, h, t, i, sparkColor, sparkAlpha, sparkRatio);
    }
  }

  Offset _driftCenter(double w, double h, _Blob b, double t) {
    final dx = w * (0.5 + 0.5 * b.amp * math.sin(2 * math.pi * (t + b.phase)));
    final dy =
        h * (0.5 + 0.5 * b.amp * math.cos(2 * math.pi * (t * 0.9 + b.phase)));
    return Offset(dx, dy);
  }

  void _paintSpark(
    Canvas canvas,
    double w,
    double h,
    double t,
    int i,
    Color color,
    double alpha,
    double sizeRatio,
  ) {
    final px =
        w * (0.5 + 0.5 * 0.55 * math.sin(2 * math.pi * (t * 1.4 + i * 0.37)));
    final py =
        h * (0.5 + 0.5 * 0.55 * math.cos(2 * math.pi * (t * 1.1 + i * 0.53)));
    final pr =
        math.min(w, h) *
        sizeRatio *
        (0.8 + 0.4 * math.sin(2 * math.pi * (t * 2.2 + i)));
    final halo = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha * opacity),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(px, py), radius: pr * 3.2));
    canvas.drawCircle(Offset(px, py), pr * 3.2, halo);
  }

  @override
  bool shouldRepaint(covariant _LiquidPainter old) =>
      old.t != t ||
      old.opacity != opacity ||
      old.isDark != isDark ||
      old.colors.primary != colors.primary ||
      old.colors.background != colors.background;
}

class _Blob {
  final Color color;
  final double phase;
  final double amp;
  final double rad;
  const _Blob(
    this.color, {
    required this.phase,
    required this.amp,
    required this.rad,
  });
}
