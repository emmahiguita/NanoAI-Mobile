part of 'mcp_graph_components.dart';

/// Pintor unificado zero-rebuild de escena 3D: malla lateral, axones y orbes.
class McpNeural3DScenePainter extends CustomPainter {
  McpNeural3DScenePainter({
    required this.controller,
    required this.visual,
  }) : super(repaint: controller);

  final McpGraphSceneController controller;
  final AutomationVisualPalette visual;

  @override
  void paint(Canvas canvas, Size size) {
    final projected = controller.projected;
    if (projected.isEmpty) return;

    final colors = visual.resolvedColors;
    final map = {for (final p in projected) p.node.id: p};
    final worldCenter = Offset(
      controller.worldSize.width * 0.5,
      controller.worldSize.height * 0.5,
    );
    final vpCenter = Offset(size.width * 0.5, size.height * 0.5);
    final intro = controller.introEased;
    final reduced = controller.reducedMotion;
    final zoomStroke = controller.zoom.clamp(0.50, 2.2);
    final now = DateTime.now();

    _drawLateralSynapseMesh(canvas, projected, intro);

    for (var i = 0; i < controller.edges.length; i++) {
      final edge = controller.edges[i];
      final fromP = map[edge.from];
      final toP = map[edge.to];
      if (fromP == null || toP == null) continue;

      final toMetrics = controller.metricsMap[edge.to];
      final isLive = (toMetrics?.inFlight ?? 0) > 0;
      final wireColor = _isRecentFailure(toMetrics, now)
          ? colors.error
          : isLive
          ? colors.info
          : edge.color;

      final midWorldXY = Offset.lerp(fromP.worldPos, toP.worldPos, 0.5)!;
      final midWorldZ = (fromP.worldZ + toP.worldZ) * 0.5 + 34.0;
      final midScreen = McpGraph3DProjection.projectPoint3D(
        Offset.lerp(worldCenter, midWorldXY, intro) ?? midWorldXY,
        midWorldZ * intro,
        worldCenter,
        vpCenter,
        reduced ? 0.18 : controller.yaw,
        reduced ? -0.14 : controller.pitch,
        controller.zoom,
        controller.pan,
      ).screen;

      final fullPath = Path()
        ..moveTo(fromP.node.offset.dx, fromP.node.offset.dy)
        ..quadraticBezierTo(
          midScreen.dx,
          midScreen.dy,
          toP.node.offset.dx,
          toP.node.offset.dy,
        );
      final metrics = fullPath.computeMetrics().toList(growable: false);
      if (metrics.isEmpty || metrics.first.length <= 0) continue;
      final metric = metrics.first;
      final axonPath = intro >= 0.999
          ? fullPath
          : metric.extractPath(0.0, metric.length * intro);

      final avgDepth = ((fromP.depth01 + toP.depth01) * 0.5).clamp(0.0, 1.0);
      final baseAlpha =
          (visual.isDark ? 0.24 : 0.22) + avgDepth * 0.28 + (isLive ? 0.35 : 0.0);

      canvas.drawPath(
        axonPath,
        Paint()
          ..color = wireColor.withValues(alpha: (baseAlpha * 0.36).clamp(0.0, 0.45))
          ..strokeWidth = ((2.6 + avgDepth * 2.0) + (isLive ? 2.0 : 0.0)) * zoomStroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
      );
      canvas.drawPath(
        axonPath,
        Paint()
          ..shader = ui.Gradient.linear(
            fromP.node.offset,
            toP.node.offset,
            [
              fromP.node.statusColor.withValues(alpha: baseAlpha.clamp(0.0, 0.92)),
              wireColor.withValues(alpha: baseAlpha.clamp(0.0, 0.95)),
            ],
          )
          ..strokeWidth = (1.05 + avgDepth * 0.75 + (isLive ? 0.8 : 0.0)) * zoomStroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );

      if (!reduced && intro > 0.75) {
        final speed = isLive ? 0.95 : (0.36 + controller.energy * 0.22);
        final headFrac = (controller.elapsedSec * speed + i * 0.21) % 1.0;
        _drawLightRibbon(
          canvas,
          metric,
          wireColor,
          headFrac,
          0.28,
          (isLive ? 2.5 : 1.7 + avgDepth * 0.6) * zoomStroke,
          1.0,
        );
        final revHead = 1.0 - ((controller.elapsedSec * 0.22 + i * 0.37) % 1.0);
        _drawLightRibbon(
          canvas,
          metric,
          colors.secondary,
          revHead,
          0.16,
          1.15 * zoomStroke,
          0.36,
          reverse: true,
        );
      }

      final ema = toMetrics?.emaLatencyMs ?? 0;
      if (ema > 0) {
        _drawLatencyPill(canvas, metric, '${ema.round()}ms', wireColor);
      }
    }

    _drawProjectedShockwaves(canvas, projected);
    for (final p in projected) {
      _drawNeuralOrb(canvas, p, controller.metricsMap[p.node.id]);
    }
    _drawResolvedOrbLabels(canvas, size, projected);
  }

  bool _isRecentFailure(McpNodeMetrics? metrics, DateTime now) {
    if (metrics == null || metrics.lastEventAt == null) return false;
    final failed =
        metrics.lastPhase == McpTelemetryPhase.failed ||
        metrics.lastPhase == McpTelemetryPhase.pinBlocked;
    return failed && now.difference(metrics.lastEventAt!).inSeconds < 5;
  }

  @override
  bool shouldRepaint(covariant McpNeural3DScenePainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.visual != visual;
}
