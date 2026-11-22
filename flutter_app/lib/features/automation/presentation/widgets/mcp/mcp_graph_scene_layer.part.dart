part of 'mcp_graph_components.dart';

enum _McpGestureMode { none, dragNode, orbit, zoomPan }

/// Controlador zero-rebuild de escena 3D: física C++20/Dart, cámara e intro.
class McpGraphSceneController extends ChangeNotifier {
  static const double minZoom = 0.25;
  static const double maxZoom = 6.0;

  final McpGraphPhysicsEngine physics = McpGraphPhysicsEngine();
  final ValueNotifier<double> zoomNotifier = ValueNotifier<double>(1.0);
  McpGraphCameraBridge? _cameraBridge;

  List<McpGraphNode> _nodes = const [];
  List<McpGraphEdge> edges = const [];
  Map<String, McpNodeMetrics> metricsMap = const {};
  Size worldSize = const Size(720, 720);
  Size viewportSize = const Size(400, 560);
  List<McpProjectedNode> projected = const [];
  final Map<String, Rect> resolvedLabelRects = {};

  double yaw = 0.22;
  double pitch = -0.16;
  double yawVel = 0.0;
  double pitchVel = 0.0;
  double zoom = 1.0;
  Offset pan = Offset.zero;
  double elapsedSec = 0.0;
  double introElapsed = 0.0;
  double energy = 0.0;

  String? _lastSignature;
  String? draggedNodeId;
  String? lastShockNodeId;
  bool freePhysics = false;
  bool orbit3D = true;
  bool reducedMotion = false;

  bool _hasInitialFit = false;
  bool _camAnimActive = false;
  double _targetZoom = 1.0;
  Offset _targetPan = Offset.zero;
  double? _targetYaw;
  double? _targetPitch;

  _McpGestureMode _gestureMode = _McpGestureMode.none;
  int _lastPointerCount = 0;
  double _gestureStartZoom = 1.0;
  double _gestureStartScale = 1.0;
  Offset _gestureStartPan = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;
  Offset _lastFocal = Offset.zero;
  Offset _lastDoubleTapPos = Offset.zero;

  double get introEased => reducedMotion
      ? 1.0
      : Curves.easeOutExpo.transform((introElapsed / 0.85).clamp(0.0, 1.0));

  /// Sincroniza nodos y anclas 3D; reinicia coreografía y encuadre si cambia la rama.
  void syncTopology(
    List<McpGraphNode> nodes,
    List<McpGraphEdge> nextEdges,
    Size nextWorldSize,
    Map<String, McpNodeMetrics> nextMetrics,
  ) {
    final sig = nodes.map((n) => n.id).join(',');
    _nodes = nodes;
    edges = nextEdges;
    worldSize = nextWorldSize;
    metricsMap = nextMetrics;
    physics.freeMode = freePhysics;
    physics.syncTopology(nodes, nextEdges, nextWorldSize);

    if (sig != _lastSignature) {
      _lastSignature = sig;
      introElapsed = 0.0;
      _camAnimActive = false;
      pan = Offset.zero;
      zoom = computeFitZoom();
      _publishZoom(zoom);
      _hasInitialFit = viewportSize.width > 1 && viewportSize.height > 1;
    }
    if (reducedMotion) {
      physics.settleInstantly();
      introElapsed = 0.85;
    }
    _reproject();
    notifyListeners();
  }

  /// Avanza un paso de física 3D, interpolación de cámara, órbita y proyección.
  void tick(double dt, double liveEnergy) {
    energy = liveEnergy;
    elapsedSec = (elapsedSec + dt.clamp(0.0, 0.05)) % 600.0;
    if (introElapsed < 0.85) {
      introElapsed = (introElapsed + dt).clamp(0.0, 0.85);
    }

    physics.freeMode = freePhysics;
    physics.step(dt, timeSec: elapsedSec, liveEnergy: energy);
    _stepCameraAnimation(dt);

    if (_gestureMode == _McpGestureMode.none && _targetYaw == null) {
      yaw += yawVel * dt;
      pitch = (pitch + pitchVel * dt).clamp(-0.78, 0.78);
      final camDamp = math.pow(0.90, dt * 60).toDouble();
      yawVel *= camDamp;
      pitchVel *= camDamp;
      if (orbit3D && !reducedMotion) {
        yaw += dt * 0.09;
        final returnBlend = 1.0 - math.pow(0.96, dt * 60).toDouble();
        pitch += (-0.16 - pitch) * returnBlend;
      }
    }

    _reproject();
    notifyListeners();
  }

  void _reproject() {
    projected = McpGraph3DProjection.project(
      nodes: _nodes,
      bodies: physics.bodies,
      worldSize: worldSize,
      viewportSize: viewportSize,
      yaw: reducedMotion ? 0.18 : yaw,
      pitch: reducedMotion ? -0.14 : pitch,
      cameraZoom: zoom,
      cameraPan: pan,
      introFactor: introEased,
      reducedMotion: reducedMotion,
    );
  }

  void triggerTelemetryShock(String nodeId, Color color, double impulse) {
    lastShockNodeId = nodeId;
    physics.triggerShockwave(nodeId, color, impulse: impulse);
    notifyListeners();
  }

  void publishMetrics(Map<String, McpNodeMetrics> next) {
    metricsMap = next;
    notifyListeners();
  }

  void _commitSceneChange() => notifyListeners();

  void resetView() {
    yawVel = 0.0;
    pitchVel = 0.0;
    physics.resetToAnchors();
    centerView(resetAngles: true);
  }

  McpShaderFrame readShaderFrame() {
    final focusP = projected.where((p) => p.node.id == 'core').firstOrNull ??
        projected.firstOrNull;
    final shockP = lastShockNodeId == null
        ? null
        : projected.where((p) => p.node.id == lastShockNodeId).firstOrNull;
    return McpShaderFrame(
      time: elapsedSec,
      energy: energy,
      focusUv: McpGraph3DProjection.toUv(focusP?.node.offset, viewportSize),
      shockUv: McpGraph3DProjection.toUv(
        shockP?.node.offset ?? focusP?.node.offset,
        viewportSize,
      ),
      shockProgress: shockP?.shockwave ?? 0.0,
      cameraTilt: Offset(
        math.sin(yaw).clamp(-1.0, 1.0),
        (pitch / 0.78).clamp(-1.0, 1.0),
      ),
      zoom: zoom,
    );
  }

  @override
  void dispose() {
    detachCameraBridge();
    zoomNotifier.dispose();
    physics.dispose();
    super.dispose();
  }
}
