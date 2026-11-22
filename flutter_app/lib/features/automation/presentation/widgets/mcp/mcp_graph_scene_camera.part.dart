part of 'mcp_graph_components.dart';

/// Cámara vectorial 3D: encuadre automático, zoom focalizado, paneo y puente HUD.
extension _McpSceneCamera on McpGraphSceneController {
  /// Conecta los botones HUD (+ / % / -) sin rebuilder ni fugas de callbacks.
  void attachCameraBridge(McpGraphCameraBridge? bridge) {
    if (identical(_cameraBridge, bridge)) return;
    detachCameraBridge();
    _cameraBridge = bridge;
    if (bridge == null) return;
    bridge.zoomIn = () => zoomBy(1.35);
    bridge.zoomOut = () => zoomBy(1.0 / 1.35);
    bridge.center = () => centerView(resetAngles: false);
    bridge.zoom.value = zoom;
  }

  /// Libera callbacks del puente HUD antes de desmontar el lienzo.
  void detachCameraBridge() {
    final bridge = _cameraBridge;
    if (bridge == null) return;
    bridge.zoomIn = null;
    bridge.zoomOut = null;
    bridge.center = null;
    _cameraBridge = null;
  }

  void _publishZoom(double nextZoom) {
    zoomNotifier.value = nextZoom;
    _cameraBridge?.zoom.value = nextZoom;
  }

  /// Calcula el zoom óptimo para encuadrar toda la constelación dentro del visor.
  double computeFitZoom() {
    if (viewportSize.width <= 1 || viewportSize.height <= 1) return 1.0;
    double spanX = worldSize.width;
    double spanY = worldSize.height;
    if (_nodes.length >= 2) {
      var minX = _nodes.first.offset.dx;
      var maxX = minX;
      var minY = _nodes.first.offset.dy;
      var maxY = minY;
      for (final n in _nodes.skip(1)) {
        minX = math.min(minX, n.offset.dx);
        maxX = math.max(maxX, n.offset.dx);
        minY = math.min(minY, n.offset.dy);
        maxY = math.max(maxY, n.offset.dy);
      }
      spanX = math.max(240.0, (maxX - minX) + 168.0);
      spanY = math.max(240.0, (maxY - minY) + 168.0);
    }
    final availW = math.max(120.0, viewportSize.width - 24.0);
    final availH = math.max(160.0, viewportSize.height - 84.0);
    return math.min(availW / spanX, availH / spanY).clamp(0.42, 1.35);
  }

  /// Actualiza el tamaño real del visor y encuadra automáticamente al primer montaje.
  void setViewportSize(Size next) {
    if (next.width <= 1 || next.height <= 1 || next == viewportSize) return;
    viewportSize = next;
    if (!_hasInitialFit) {
      zoom = computeFitZoom();
      pan = Offset.zero;
      _publishZoom(zoom);
      _hasInitialFit = true;
    } else {
      pan = _clampPan(pan, zoom);
    }
    _reproject();
    _commitSceneChange();
  }

  /// Acerca o aleja suavemente conservando bajo el dedo/cursor el punto focal.
  void zoomBy(double factor, {Offset? focalPoint}) {
    final baseZoom = _camAnimActive ? _targetZoom : zoom;
    final basePan = _camAnimActive ? _targetPan : pan;
    final nextZoom = (baseZoom * factor).clamp(
      McpGraphSceneController.minZoom,
      McpGraphSceneController.maxZoom,
    );
    final focal = focalPoint ?? Offset(viewportSize.width * 0.5, viewportSize.height * 0.5);
    final vpCenter = Offset(viewportSize.width * 0.5, viewportSize.height * 0.5);
    final ratio = nextZoom / baseZoom;
    final nextPan = (focal - vpCenter) - ((focal - vpCenter - basePan) * ratio);
    _animateCameraTo(nextZoom, _clampPan(nextPan, nextZoom));
  }

  /// Reencuadra la constelación al centro; opcionalmente restaura ángulos 3D.
  void centerView({bool resetAngles = false}) => _animateCameraTo(
        computeFitZoom(),
        Offset.zero,
        nextYaw: resetAngles ? 0.22 : null,
        nextPitch: resetAngles ? -0.16 : null,
      );

  /// Enfoca y acerca un orbe concreto al centro tras doble toque.
  void focusOnNode(McpProjectedNode p) {
    final targetZoom = 2.4.clamp(
      McpGraphSceneController.minZoom,
      McpGraphSceneController.maxZoom,
    );
    final vpCenter = Offset(viewportSize.width * 0.5, viewportSize.height * 0.5);
    final nextPan = (vpCenter + pan - p.node.offset) * (targetZoom / zoom);
    _animateCameraTo(targetZoom, _clampPan(nextPan, targetZoom));
  }

  void _animateCameraTo(
    double nextZoom,
    Offset nextPan, {
    double? nextYaw,
    double? nextPitch,
  }) {
    if (reducedMotion) {
      zoom = nextZoom;
      pan = nextPan;
      if (nextYaw != null) yaw = nextYaw;
      if (nextPitch != null) pitch = nextPitch;
      _camAnimActive = false;
      _publishZoom(zoom);
      _reproject();
      _commitSceneChange();
      return;
    }
    _targetZoom = nextZoom;
    _targetPan = nextPan;
    _targetYaw = nextYaw;
    _targetPitch = nextPitch;
    _camAnimActive = true;
    _commitSceneChange();
  }

  /// Avanza un paso de interpolación exponencial de zoom, paneo y orientación.
  void _stepCameraAnimation(double dt) {
    if (!_camAnimActive) return;
    final blend = 1.0 - math.pow(0.0008, dt).toDouble();
    zoom += (_targetZoom - zoom) * blend;
    pan += (_targetPan - pan) * blend;
    if (_targetYaw != null) yaw += (_targetYaw! - yaw) * blend;
    if (_targetPitch != null) pitch += (_targetPitch! - pitch) * blend;
    final done = (_targetZoom - zoom).abs() < 0.003 &&
        (_targetPan - pan).distance < 0.5 &&
        (_targetYaw == null || (_targetYaw! - yaw).abs() < 0.003) &&
        (_targetPitch == null || (_targetPitch! - pitch).abs() < 0.003);
    if (done) {
      zoom = _targetZoom;
      pan = _targetPan;
      if (_targetYaw != null) yaw = _targetYaw!;
      if (_targetPitch != null) pitch = _targetPitch!;
      _targetYaw = null;
      _targetPitch = null;
      _camAnimActive = false;
    }
    _publishZoom(zoom);
  }

  Offset _clampPan(Offset p, double z) {
    final maxSpan = math.max(
      viewportSize.longestSide * 0.65,
      worldSize.longestSide * z * 0.72,
    );
    return Offset(p.dx.clamp(-maxSpan, maxSpan), p.dy.clamp(-maxSpan, maxSpan));
  }
}
