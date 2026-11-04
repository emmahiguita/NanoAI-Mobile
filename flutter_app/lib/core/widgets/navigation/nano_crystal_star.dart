// nano_crystal_star.dart — Emblema de estrella de cristal radiante para Nano AI.
// QUÉ HACE: Renderiza el astro/estrella 3D de 4 puntas facetada en cristal Liquid Glass,
// con reflejos especulares, gradientes adaptados al tema universal y destellos centrales.
// CÓMO FUNCIONA: Dibuja 4 facetas triangulares con sombreado especular y color primario del tema.
// POR QUÉ: Representa la identidad visual nativa de Nano AI en el FAB (< 150 líneas, SOLID).
library;

import 'package:flutter/material.dart';

class NanoCrystalStar extends StatelessWidget {
  const NanoCrystalStar({
    super.key,
    this.size = 28.0,
    required this.isDark,
    this.primaryColor,
  });

  final double size;
  final bool isDark;
  final Color? primaryColor;

  @override
  Widget build(BuildContext context) {
    final effectivePrimary = primaryColor ??
        (isDark ? const Color(0xFF818CF8) : const Color(0xFF6366F1));

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CrystalStarPainter(
          isDark: isDark,
          primaryColor: effectivePrimary,
        ),
      ),
    );
  }
}

class _CrystalStarPainter extends CustomPainter {
  const _CrystalStarPainter({
    required this.isDark,
    required this.primaryColor,
  });

  final bool isDark;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final rOuter = size.width * 0.46;
    final rInner = rOuter * 0.22;
    final center = Offset(cx, cy);

    // 0. Resplandor radial de fondo adaptado al color primario del tema
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primaryColor.withValues(alpha: isDark ? 0.45 : 0.35),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: rOuter * 1.15));
    canvas.drawCircle(center, rOuter * 1.1, glowPaint);

    final pTop = Offset(cx, cy - rOuter);
    final pRight = Offset(cx + rOuter, cy);
    final pBottom = Offset(cx, cy + rOuter);
    final pLeft = Offset(cx - rOuter, cy);

    // Faceta 1: Superior-Izquierda (Brillo principal especular)
    final pathTL = Path()
      ..moveTo(cx, cy)
      ..lineTo(pTop.dx, pTop.dy)
      ..quadraticBezierTo(cx - rInner, cy - rInner, pLeft.dx, pLeft.dy)
      ..close();

    final paintTL = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          primaryColor.withValues(alpha: isDark ? 0.40 : 0.30),
        ],
      ).createShader(Rect.fromPoints(pLeft, pTop));
    canvas.drawPath(pathTL, paintTL);

    // Faceta 2: Superior-Derecha (Luz suave del tema)
    final pathTR = Path()
      ..moveTo(cx, cy)
      ..lineTo(pTop.dx, pTop.dy)
      ..quadraticBezierTo(cx + rInner, cy - rInner, pRight.dx, pRight.dy)
      ..close();

    final paintTR = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          primaryColor.withValues(alpha: isDark ? 0.85 : 0.70),
          primaryColor.withValues(alpha: isDark ? 0.50 : 0.40),
        ],
      ).createShader(Rect.fromPoints(pTop, pRight));
    canvas.drawPath(pathTR, paintTR);

    // Faceta 3: Inferior-Derecha (Sombra rica del tema)
    final pathBR = Path()
      ..moveTo(cx, cy)
      ..lineTo(pRight.dx, pRight.dy)
      ..quadraticBezierTo(cx + rInner, cy + rInner, pBottom.dx, pBottom.dy)
      ..close();

    final paintBR = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          primaryColor,
          primaryColor.withValues(alpha: isDark ? 0.65 : 0.85),
        ],
      ).createShader(Rect.fromPoints(pRight, pBottom));
    canvas.drawPath(pathBR, paintBR);

    // Faceta 4: Inferior-Izquierda (Refracción media)
    final pathBL = Path()
      ..moveTo(cx, cy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..quadraticBezierTo(cx - rInner, cy + rInner, pLeft.dx, pLeft.dy)
      ..close();

    final paintBL = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          primaryColor.withValues(alpha: isDark ? 0.70 : 0.55),
          primaryColor.withValues(alpha: isDark ? 0.45 : 0.35),
        ],
      ).createShader(Rect.fromPoints(pBottom, pLeft));
    canvas.drawPath(pathBL, paintBL);

    // 5. Destello central blanco brillante (Core Gleam)
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white,
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: rInner * 1.5));
    canvas.drawCircle(center, rInner * 1.4, corePaint);

    // 6. Líneas sutiles de facetado
    final creasePaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.45 : 0.70)
      ..strokeWidth = 0.65
      ..style = PaintingStyle.stroke;

    canvas.drawLine(pTop, pBottom, creasePaint);
    canvas.drawLine(pLeft, pRight, creasePaint);
  }

  @override
  bool shouldRepaint(covariant _CrystalStarPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.primaryColor != primaryColor;
}
