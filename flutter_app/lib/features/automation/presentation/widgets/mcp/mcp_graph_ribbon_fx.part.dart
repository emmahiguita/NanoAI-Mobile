part of 'mcp_graph_components.dart';

/// Primitivas de malla sináptica y cintas continuas de potencial de acción.
extension _McpAxonRibbonFx on McpNeural3DScenePainter {
  void _drawLateralSynapseMesh(
    Canvas canvas,
    List<McpProjectedNode> projected,
    double intro,
  ) {
    if (projected.length < 3 || intro < 0.3) return;
    final satellites = [
      for (final p in projected)
        if (p.node.type != McpGraphNodeType.core) p,
    ];
    final maxDist = 280.0 * controller.zoom.clamp(0.35, 3.0);
    final meshPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75 * controller.zoom.clamp(0.6, 1.8)
      ..color = visual.accent.withValues(
        alpha: (visual.isDark ? 0.12 : 0.09) * intro,
      );
    for (var i = 0; i < satellites.length; i++) {
      final a = satellites[i];
      final b = satellites[(i + 1) % satellites.length];
      if ((a.node.offset - b.node.offset).distance < maxDist) {
        canvas.drawLine(a.node.offset, b.node.offset, meshPaint);
      }
    }
  }

  /// Dibuja pulsos continuos de potencial sináptico armonizados en claro y oscuro.
  void _drawLightRibbon(
    Canvas canvas,
    ui.PathMetric metric,
    Color color,
    double headFrac,
    double spanFrac,
    double width,
    double opacity, {
    bool reverse = false,
  }) {
    final len = metric.length;
    final startFrac = reverse
        ? headFrac.clamp(0.0, 1.0)
        : (headFrac - spanFrac).clamp(0.0, 1.0);
    final endFrac = reverse
        ? (headFrac + spanFrac).clamp(0.0, 1.0)
        : headFrac.clamp(0.0, 1.0);
    if ((endFrac - startFrac) < 0.02) return;

    final fade = math.min(
      (headFrac / 0.12).clamp(0.0, 1.0),
      ((1.0 - headFrac) / 0.12).clamp(0.0, 1.0),
    );
    final aDist = len * startFrac;
    final bDist = len * endFrac;
    final pStart = metric.getTangentForOffset(aDist)?.position;
    final pEnd = metric.getTangentForOffset(bDist)?.position;
    if (pStart == null || pEnd == null) return;

    final ribbon = metric.extractPath(aDist, bDist);
    final headColor = visual.isDark
        ? Colors.white
        : Color.lerp(color, Colors.white, 0.25)!;
    final gradColors = reverse
        ? [
            headColor.withValues(alpha: opacity * fade),
            color.withValues(alpha: opacity * fade * 0.75),
            Colors.transparent,
          ]
        : [
            Colors.transparent,
            color.withValues(alpha: opacity * fade * 0.80),
            headColor.withValues(alpha: opacity * fade),
          ];
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = ui.Gradient.linear(
          pStart,
          pEnd,
          gradColors,
          const [0.0, 0.55, 1.0],
        )
        ..strokeWidth = width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    final headPos = reverse ? pStart : pEnd;
    canvas.drawCircle(
      headPos,
      width * 1.15,
      Paint()
        ..color = headColor.withValues(alpha: 0.92 * opacity * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3.0),
    );
  }

  /// Pinta la latencia EMA observada sobre el punto medio de la conexión.
  void _drawLatencyPill(
    Canvas canvas,
    ui.PathMetric metric,
    String label,
    Color color,
  ) {
    final mid = metric.getTangentForOffset(metric.length * 0.5);
    if (mid == null) return;
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 9.0,
          fontWeight: FontWeight.w700,
          color: visual.text,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(
      center: mid.position,
      width: tp.width + 10,
      height: tp.height + 4,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(rrect, Paint()..color = visual.surface.withValues(alpha: 0.90));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    tp.paint(canvas, Offset(rect.left + 5, rect.top + 2));
  }

  /// Dibuja ondas expansivas 3D cuando hay tráfico real de telemetría.
  void _drawProjectedShockwaves(
    Canvas canvas,
    List<McpProjectedNode> projectedNodes,
  ) {
    for (final p in projectedNodes) {
      final w = p.shockwave;
      if (w <= 0.0 || w >= 1.0) continue;
      final baseAlpha = ((1.0 - w) * 0.72).clamp(0.0, 1.0);
      for (var ring = 0; ring < 2; ring++) {
        final radius = p.orbRadius + (w * 74.0 - ring * 16.0) * p.scale;
        if (radius <= 0) continue;
        canvas.drawCircle(
          p.node.offset,
          radius,
          Paint()
            ..color = p.shockColor.withValues(
              alpha: baseAlpha * (ring == 0 ? 1.0 : 0.50),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = (ring == 0 ? 2.0 : 1.1) * p.scale,
        );
      }
    }
  }
}
