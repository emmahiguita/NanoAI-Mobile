part of 'mcp_graph_components.dart';

/// Solver anti-colisión y pintado de etiquetas flotantes para orbes 3D.
extension _McpOrbOverlayRenderer on McpNeural3DScenePainter {
  /// Posiciona y pinta todas las píldoras sin solapar orbes ni otras etiquetas.
  void _drawResolvedOrbLabels(
    Canvas canvas,
    Size size,
    List<McpProjectedNode> projected,
  ) {
    controller.resolvedLabelRects.clear();
    final introAlpha = ((controller.introEased - 0.42) / 0.58).clamp(0.0, 1.0);
    if (introAlpha <= 0.02) return;

    final occupied = <Rect>[
      for (final p in projected)
        Rect.fromCircle(center: p.node.offset, radius: p.orbRadius + 5.0),
    ];
    final ordered = projected.toList()
      ..sort((a, b) {
        if (a.node.type == McpGraphNodeType.core) return -1;
        if (b.node.type == McpGraphNodeType.core) return 1;
        return b.depth01.compareTo(a.depth01);
      });

    for (final p in ordered) {
      if (controller.zoom < 0.38 && p.node.type != McpGraphNodeType.core) continue;
      final metrics = controller.metricsMap[p.node.id];
      final alpha = ((0.68 + 0.32 * p.depth01) * introAlpha).clamp(0.0, 1.0);
      final raw = p.node.title.trim();
      final shortTitle = raw.length > 16 ? '${raw.substring(0, 15)}…' : raw;
      final hasLat = metrics != null && metrics.emaLatencyMs > 0;
      final text = hasLat && p.depth01 > 0.35
          ? '$shortTitle · ${metrics.emaLatencyMs.round()}ms'
          : shortTitle;
      final fontSize = (10.5 * (0.76 + 0.24 * controller.zoom)).clamp(9.0, 15.0);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            color: visual.text.withValues(alpha: alpha),
          ),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout(
          maxWidth: (132.0 * (0.8 + 0.2 * controller.zoom)).clamp(108.0, 200.0),
        );

      final pillW = tp.width + 16.0;
      final pillH = tp.height + 6.0;
      final gap = (8.0 * p.scale).clamp(6.0, 14.0);
      final picked = _pickNonOverlappingRect(
        p.node.offset,
        p.orbRadius,
        gap,
        pillW,
        pillH,
        size,
        occupied,
      );
      occupied.add(picked.rect.inflate(3.0));
      controller.resolvedLabelRects[p.node.id] = picked.rect;

      if (picked.displaced) {
        _drawLabelLeader(
          canvas,
          p.node.offset,
          p.orbRadius,
          picked.rect,
          p.node.statusColor,
          alpha,
        );
      }
      _paintLabelPill(canvas, picked.rect, tp, p.node.statusColor, alpha);
    }
  }

  ({Rect rect, bool displaced}) _pickNonOverlappingRect(
    Offset c,
    double r,
    double gap,
    double w,
    double h,
    Size viewport,
    List<Rect> occupied,
  ) {
    final baseY = c.dy + r + gap + h * 0.5;
    final topY = c.dy - r - gap - h * 0.5;
    final candidates = <Offset>[
      Offset(c.dx, baseY),
      Offset(c.dx, topY),
      Offset(c.dx + r + 8.0 + w * 0.5, c.dy),
      Offset(c.dx - r - 8.0 - w * 0.5, c.dy),
      Offset(c.dx + 20.0, baseY + 20.0),
      Offset(c.dx - 20.0, baseY + 20.0),
      Offset(c.dx + 20.0, topY - 20.0),
      Offset(c.dx - 20.0, topY - 20.0),
      Offset(c.dx, baseY + 38.0),
      Offset(c.dx, topY - 38.0),
    ];

    const minX = 8.0;
    const minY = 56.0;
    final maxX = math.max(minX, viewport.width - 8.0 - w);
    final maxY = math.max(minY, viewport.height - 8.0 - h);

    Rect bestRect = Rect.zero;
    double bestOverlap = double.infinity;
    var bestIndex = 0;
    for (var i = 0; i < candidates.length; i++) {
      final left = (candidates[i].dx - w * 0.5).clamp(minX, maxX);
      final top = (candidates[i].dy - h * 0.5).clamp(minY, maxY);
      final rect = Rect.fromLTWH(left, top, w, h);
      double overlap = 0.0;
      for (final occ in occupied) {
        if (!rect.overlaps(occ)) continue;
        final inter = rect.intersect(occ);
        overlap += math.max(0.0, inter.width) * math.max(0.0, inter.height);
      }
      if (overlap == 0.0) return (rect: rect, displaced: i > 0);
      if (overlap < bestOverlap) {
        bestOverlap = overlap;
        bestRect = rect;
        bestIndex = i;
      }
    }
    return (rect: bestRect, displaced: bestIndex > 0);
  }

  void _drawLabelLeader(
    Canvas canvas,
    Offset c,
    double r,
    Rect pillRect,
    Color color,
    double alpha,
  ) {
    final v = pillRect.center - c;
    final dist = v.distance;
    if (dist <= r + 4.0) return;
    final start = c + (v / dist) * (r + 1.0);
    final tX = v.dx.abs() > 0.01 ? (pillRect.width * 0.5) / v.dx.abs() : 1.0;
    final tY = v.dy.abs() > 0.01 ? (pillRect.height * 0.5) / v.dy.abs() : 1.0;
    final end = pillRect.center - v * math.min(tX, tY).clamp(0.0, 1.0);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color.withValues(alpha: 0.42 * alpha)
        ..strokeWidth = 0.85,
    );
  }

  void _paintLabelPill(
    Canvas canvas,
    Rect rect,
    TextPainter tp,
    Color borderAccent,
    double alpha,
  ) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(11));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = visual.surface.withValues(
          alpha: (visual.isDark ? 0.90 : 0.95) * alpha,
        ),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderAccent.withValues(alpha: 0.44 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
    tp.paint(canvas, Offset(rect.left + 8.0, rect.top + 3.0));
  }
}
