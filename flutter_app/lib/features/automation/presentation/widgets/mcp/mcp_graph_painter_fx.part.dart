part of 'mcp_graph_components.dart';

/// Renderizador de orbes 3D en cristal óptico (Phong + Fresnel) y anillos.
extension _McpNeuralOrbRenderer on McpNeural3DScenePainter {
  /// Dibuja un orbe 3D completo (halo, anillos, esfera cromática, icono y texto).
  void _drawNeuralOrb(
    Canvas canvas,
    McpProjectedNode p,
    McpNodeMetrics? metrics,
  ) {
    final center = p.node.offset;
    final r = p.orbRadius;
    final colors = visual.resolvedColors;
    final isCore = p.node.type == McpGraphNodeType.core;
    final isMcp = p.node.type == McpGraphNodeType.mcp;
    final inFlight = (metrics?.inFlight ?? 0) > 0;
    final isDark = visual.isDark;
    final accent = inFlight ? colors.info : p.node.statusColor;

    // 1. Halo atmosférico suave proporcional a profundidad y tráfico vivo
    final haloR = r * (isCore ? 2.20 : 1.90);
    final haloAlpha =
        (isDark ? 0.22 : 0.14) + p.depth01 * 0.12 + (inFlight ? 0.24 : 0.0);
    canvas.drawCircle(
      center,
      haloR,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          haloR,
          [
            accent.withValues(alpha: haloAlpha.clamp(0.0, 0.62)),
            Colors.transparent,
          ],
        ),
    );

    if (isCore || isMcp) {
      _drawOrbitalRings(canvas, center, r, accent, isCore, inFlight, p.scale);
    }

    // 2. Esfera de cristal óptico 3D con tono cromático rico y contraste limpio
    final lightFocus = center + Offset(-r * 0.32, -r * 0.34);
    final rimColor = Color.lerp(
      accent,
      isDark ? colors.background : Colors.black,
      isDark ? 0.56 : 0.26,
    )!;
    final highlightColor = Color.lerp(accent, Colors.white, isDark ? 0.34 : 0.26)!;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          lightFocus,
          r * 1.42,
          [
            highlightColor,
            accent,
            Color.lerp(accent, rimColor, 0.5)!,
            rimColor,
          ],
          const [0.0, 0.38, 0.78, 1.0],
        ),
    );

    // 3. Borde Fresnel nítido y reflejo especular superior-izquierdo discreto
    canvas.drawCircle(
      center,
      math.max(1.0, r - 0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isCore || inFlight ? 1.5 : 1.15) * p.scale.clamp(0.6, 2.2)
        ..shader = ui.Gradient.linear(
          center + Offset(-r, -r),
          center + Offset(r, r),
          [
            Colors.white.withValues(alpha: isDark ? 0.68 : 0.85),
            accent.withValues(alpha: 0.48),
            Colors.transparent,
          ],
          const [0.0, 0.55, 1.0],
        ),
    );
    canvas.save();
    canvas.translate(center.dx - r * 0.34, center.dy - r * 0.38);
    canvas.rotate(-0.58);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.42, height: r * 0.16),
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.42 : 0.48),
    );
    canvas.restore();

    final iconColor = accent.computeLuminance() > 0.52
        ? const Color(0xFF0F172A)
        : Colors.white;
    if (isCore) {
      canvas.drawCircle(
        center,
        r * 1.18,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.15 * p.scale).clamp(0.8, 2.4)
          ..color = accent.withValues(alpha: isDark ? 0.35 : 0.28),
      );
    }
    _drawOrbIcon(canvas, center, p.node.icon, r * 0.80, iconColor);
  }

  /// Dibuja el icono vectorial centrado dentro del orbe con contraste verificado.
  void _drawOrbIcon(
    Canvas canvas,
    Offset center,
    IconData icon,
    double size,
    Color iconColor,
  ) {
    final lightIcon = iconColor.computeLuminance() > 0.5;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: iconColor,
          shadows: lightIcon
              ? const [Shadow(color: Color(0x55000000), blurRadius: 3)]
              : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width * 0.5, tp.height * 0.5));
  }

  void _drawOrbitalRings(
    Canvas canvas,
    Offset center,
    double r,
    Color accent,
    bool isCore,
    bool inFlight,
    double scale,
  ) {
    final ringCount = isCore ? 3 : 1;
    final t = controller.reducedMotion ? 0.0 : controller.elapsedSec;
    final secondary = visual.resolvedColors.secondary;
    final dotColor = visual.isDark
        ? Colors.white.withValues(alpha: 0.9)
        : accent.withValues(alpha: 0.85);
    for (var i = 0; i < ringCount; i++) {
      final speed = i == 0 ? 0.65 : (i == 1 ? -0.48 : 0.32);
      final angle = (0.45 * (i + 1)) + t * speed;
      final rx = r * (1.36 + i * 0.20);
      final ry = r * (0.44 + (i % 2) * 0.14);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        Paint()
          ..color = (i == 1 ? secondary : accent).withValues(
            alpha: inFlight ? 0.72 : 0.46,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.05 * scale).clamp(0.65, 2.6),
      );
      final satTheta = t * (i == 0 ? 2.1 : -1.7) + i * 2.1;
      canvas.drawCircle(
        Offset(math.cos(satTheta) * rx, math.sin(satTheta) * ry),
        (1.9 * scale).clamp(1.1, 4.2),
        Paint()..color = dotColor,
      );
      canvas.restore();
    }
  }
}
