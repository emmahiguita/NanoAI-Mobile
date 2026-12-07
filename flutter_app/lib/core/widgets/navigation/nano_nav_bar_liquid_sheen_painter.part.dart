// nano_nav_bar_liquid_sheen_painter.part.dart — Pintor GPU Liquid Glass de la barra.
// QUÉ HACE: Renderiza el shader SDF Smooth Union `nano_bar_liquid_glass.frag` solo durante
//   interacción o energía activa (`deform >= 0.004`), con 0 draw calls en reposo.
// CÓMO FUNCIONA: Reutiliza una única instancia de `FragmentShader` evitando alocaciones por frame.
// POR QUÉ: Separa el pintor GPU del controlador de ciclo de vida/energía (< 80 líneas, SRP).
part of 'nano_nav_bar_liquid_sheen.dart';

ui.FragmentShader? _sharedBarGlassShader;

class _LiquidBarSheenPainter extends CustomPainter {
  const _LiquidBarSheenPainter({
    required this.secs,
    required this.tilt,
    required this.touchUv,
    required this.deform,
    required this.borderRadius,
    required this.isDark,
    required this.accent,
    this.program,
  });

  final double secs, deform;
  final Offset tilt, touchUv;
  final BorderRadius borderRadius;
  final bool isDark;
  final Color accent;
  final ui.FragmentProgram? program;

  @override
  void paint(Canvas canvas, Size size) {
    // En reposo completo evita cualquier llamada GPU sobre la cápsula del dock.
    if (size.isEmpty || deform < 0.004) return;
    final rect = Offset.zero & size;
    final prog = program;
    if (prog != null) {
      final shader = (_sharedBarGlassShader ??= prog.fragmentShader())
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, borderRadius.topLeft.x)
        ..setFloat(3, secs)
        ..setFloat(4, tilt.dx)
        ..setFloat(5, tilt.dy)
        ..setFloat(6, touchUv.dx)
        ..setFloat(7, touchUv.dy)
        ..setFloat(8, deform.clamp(0.0, 1.0))
        ..setFloat(9, isDark ? 1.0 : 0.0)
        ..setFloat(10, accent.r)
        ..setFloat(11, accent.g)
        ..setFloat(12, accent.b);
      canvas.drawRect(rect, Paint()..shader = shader);
      return;
    }
    final rrect = borderRadius.toRRect(rect.deflate(0.55));
    final rimColor =
        Color.lerp(Colors.white, accent, isDark ? 0.55 : 0.45) ?? accent;
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = rimColor.withValues(alpha: (isDark ? 0.34 : 0.65) * deform.clamp(0.0, 1.0));
    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidBarSheenPainter old) =>
      old.secs != secs ||
      old.tilt != tilt ||
      old.touchUv != touchUv ||
      old.deform != deform ||
      old.borderRadius != borderRadius ||
      old.isDark != isDark ||
      old.accent != accent ||
      old.program != program;
}
