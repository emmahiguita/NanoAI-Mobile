part of 'mcp_graph_components.dart';

/// Lienzo neuronal 3D zero-rebuild impulsado por [McpGraphSceneController].
class McpGraphCanvas extends StatefulWidget {
  const McpGraphCanvas({
    super.key,
    required this.worldSize,
    required this.viewportSize,
    required this.nodes,
    required this.edges,
    required this.visual,
    required this.onNodeTap,
    this.cameraBridge,
    this.telemetryBus,
    this.freePhysics = false,
    this.orbit3D = true,
    this.resetToken = 0,
    this.onNativeEngineDetected,
  });

  final Size worldSize;
  final Size viewportSize;
  final McpGraphCameraBridge? cameraBridge;
  final List<McpGraphNode> nodes;
  final List<McpGraphEdge> edges;
  final AutomationVisualPalette visual;
  final ValueChanged<McpGraphNode> onNodeTap;
  final McpExecutionTelemetryBus? telemetryBus;
  final bool freePhysics;
  final bool orbit3D;
  final int resetToken;
  final ValueChanged<bool>? onNativeEngineDetected;

  @override
  State<McpGraphCanvas> createState() => _McpGraphCanvasState();
}

class _McpGraphCanvasState extends State<McpGraphCanvas>
    with SingleTickerProviderStateMixin {
  final McpGraphSceneController _controller = McpGraphSceneController();
  late final Ticker _ticker;
  StreamSubscription<McpTelemetryEvent>? _telemetrySub;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _controller
      ..freePhysics = widget.freePhysics
      ..orbit3D = widget.orbit3D
      ..setViewportSize(widget.viewportSize)
      ..syncTopology(
        widget.nodes,
        widget.edges,
        widget.worldSize,
        widget.telemetryBus?.nodeMetricsSnapshot ?? const {},
      )
      ..attachCameraBridge(widget.cameraBridge);
    _ticker = createTicker(_onTick);
    _subscribeTelemetry();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onNativeEngineDetected?.call(
          _controller.physics.isNativeCppActive,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled =
        MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context);
    _controller.reducedMotion = disabled;
    if (disabled) {
      if (_ticker.isActive) _ticker.stop();
      _controller.physics.settleInstantly();
      _controller.introElapsed = 0.85;
    } else if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant McpGraphCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller
      ..attachCameraBridge(widget.cameraBridge)
      ..freePhysics = widget.freePhysics
      ..orbit3D = widget.orbit3D
      ..metricsMap = widget.telemetryBus?.nodeMetricsSnapshot ?? const {};
    if (oldWidget.viewportSize != widget.viewportSize) {
      _controller.setViewportSize(widget.viewportSize);
    }
    if (oldWidget.nodes != widget.nodes ||
        oldWidget.edges != widget.edges ||
        oldWidget.worldSize != widget.worldSize) {
      _controller.syncTopology(
        widget.nodes,
        widget.edges,
        widget.worldSize,
        widget.telemetryBus?.nodeMetricsSnapshot ?? const {},
      );
    }
    if (widget.resetToken != oldWidget.resetToken) _controller.resetView();
    if (!identical(widget.telemetryBus, oldWidget.telemetryBus)) {
      unawaited(_telemetrySub?.cancel());
      _subscribeTelemetry();
    }
  }

  void _subscribeTelemetry() {
    final colors = widget.visual.resolvedColors;
    _telemetrySub = widget.telemetryBus?.events.listen((event) {
      if (!mounted) return;
      final snapshot = widget.telemetryBus?.nodeMetricsSnapshot ?? const {};
      if (_controller.reducedMotion) {
        _controller.publishMetrics(snapshot);
        return;
      }
      _controller.metricsMap = snapshot;
      final color = _shockColorForPhase(event.phase, widget.visual);
      _controller
        ..triggerTelemetryShock('mcp.tool.${event.qualifiedName}', color, 28.0)
        ..triggerTelemetryShock('mcp.server.${event.serverId}', color, 18.0)
        ..triggerTelemetryShock('core', colors.accent, 10.0);
    });
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    final dt = _lastTick == Duration.zero
        ? 0.016
        : (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    _controller.tick(dt, widget.telemetryBus?.liveEnergy ?? 0.0);
  }

  @override
  void dispose() {
    unawaited(_telemetrySub?.cancel());
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.viewportSize.width,
      height: widget.viewportSize.height,
      child: Stack(
        children: [
          McpNeuralShaderBackdrop(
            size: widget.viewportSize,
            repaint: _controller,
            frameReader: _controller.readShaderFrame,
            accent: widget.visual.accent,
            secondary: widget.visual.resolvedColors.secondary,
            isDark: widget.visual.isDark,
            reducedMotion: _controller.reducedMotion,
          ),
          Listener(
            onPointerSignal: _controller.handlePointerSignal,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _controller.handleTapUp(d, widget.onNodeTap),
              onDoubleTapDown: _controller.handleDoubleTapDown,
              onDoubleTap: _controller.handleDoubleTap,
              onScaleStart: _controller.handleScaleStart,
              onScaleUpdate: _controller.handleScaleUpdate,
              onScaleEnd: _controller.handleScaleEnd,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: widget.viewportSize,
                  painter: McpNeural3DScenePainter(
                    controller: _controller,
                    visual: widget.visual,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
