part of 'mcp_graph_physics.dart';

/// Estado dinámico 3D mutable de un cuerpo físico vinculado a un [McpGraphNode].
class McpPhysicsBody {
  McpPhysicsBody({
    required this.id,
    required this.position,
    required this.anchor,
    required this.restZ,
    required this.phaseSeed,
    double? z,
    this.velocity = Offset.zero,
    this.zVelocity = 0.0,
    this.mass = 1.0,
    this.pinned = false,
    this.shockwave = 0.0,
    this.shockColor = const Color(0xFF38BDF8),
  }) : z = z ?? restZ,
       targetZ = restZ;

  final String id;
  final double restZ;
  final double phaseSeed;
  Offset position;
  Offset velocity;
  Offset anchor;
  double z;
  double targetZ;
  double zVelocity;
  final double mass;
  bool pinned;
  double shockwave;
  Color shockColor;
}
