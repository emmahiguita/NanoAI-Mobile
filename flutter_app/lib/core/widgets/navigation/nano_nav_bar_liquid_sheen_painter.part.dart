// nano_nav_bar_liquid_sheen_painter.part.dart — Pintor GPU Liquid Glass de la barra.
// QUÉ HACE: Renderiza el shader SDF `nano_bar_liquid_glass.frag` (o borde ligero fallback).
// CÓMO FUNCIONA: Recibe fase, inclinación, toque y deformación desde `NanoNavBarLiquidSheen`.
// POR QUÉ: Separa el pintor GPU del controlador de ciclo de vida/energía (< 80 líneas).
part of 'nano_nav_bar_liquid_sheen.dart';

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
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final prog = program;
    if (prog != null) {
      final shader = prog.fragmentShader()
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
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: isDark ? 0.24 : 0.65);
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
