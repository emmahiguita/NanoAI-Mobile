/// Proyección perspectiva 3D real con matriz rotacional (yaw, pitch), zoom y pan.
///
/// Rota coordenadas espaciales `(x, y, z)` alrededor del centro mundial,
/// aplica perspectiva focal, zoom vectorial continuo y orden Z atrás-adelante.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'mcp_graph_components.dart';
import 'mcp_graph_physics.dart';

/// Instantánea 3D proyectada para axones, orbes vectoriales e impacto táctil.
class McpProjectedNode {
  const McpProjectedNode({
    required this.node,
    required this.worldPos,
    required this.worldZ,
    required this.z,
    required this.scale,
    required this.depth01,
    required this.orbRadius,
    required this.shockwave,
    required this.shockColor,
  });

  final McpGraphNode node;
  final Offset worldPos;
  final double worldZ;
  final double z;
  final double scale;
  final double depth01;
  final double orbRadius;
  final double shockwave;
  final Color shockColor;
}

/// Transformaciones 3D puras: rotación Y/X, perspectiva, cámara e inversa táctil.
abstract final class McpGraph3DProjection {
  static const double focalLength = 980.0;

  /// Rota `(xy, z)` en torno a [worldCenter] y proyecta al visor con [cameraZoom] y [cameraPan].
  static ({Offset screen, double z, double scale}) projectPoint3D(
    Offset xy,
    double z,
    Offset worldCenter,
    Offset viewportCenter,
    double yaw,
    double pitch,
    double cameraZoom,
    Offset cameraPan,
  ) {
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    final rx = xy.dx - worldCenter.dx;
    final ry = xy.dy - worldCenter.dy;

    final x1 = rx * cosY + z * sinY;
    final z1 = -rx * sinY + z * cosY;
    final y2 = ry * cosP - z1 * sinP;
    final z2 = ry * sinP + z1 * cosP;

    final persp = (focalLength / (focalLength - z2)).clamp(0.58, 1.55);
    final totalScale = persp * cameraZoom;
    return (
      screen: Offset(
        viewportCenter.dx + cameraPan.dx + x1 * totalScale,
        viewportCenter.dy + cameraPan.dy + y2 * totalScale,
      ),
      z: z2,
      scale: totalScale,
    );
  }

  /// Proyecta la constelación completa escalando cada orbe en vectores puros sin pixelado.
  static List<McpProjectedNode> project({
    required List<McpGraphNode> nodes,
    required Map<String, McpPhysicsBody> bodies,
    required Size worldSize,
    required Size viewportSize,
    required double yaw,
    required double pitch,
    required double cameraZoom,
    required Offset cameraPan,
    required double introFactor,
    required bool reducedMotion,
  }) {
    final worldCenter = Offset(worldSize.width * 0.5, worldSize.height * 0.5);
    final vpCenter = Offset(viewportSize.width * 0.5, viewportSize.height * 0.5);
    final intro = reducedMotion ? 1.0 : introFactor.clamp(0.0, 1.0);
    final projected = <McpProjectedNode>[];

    for (var i = 0; i < nodes.length; i++) {
      final rawNode = nodes[i];
      final body = bodies[rawNode.id];
      final worldPos = body?.position ?? rawNode.offset;
      final worldZ = body?.z ?? 0.0;

      final animPos = Offset.lerp(worldCenter, worldPos, intro) ?? worldPos;
      final animZ = worldZ * intro;

      final p = projectPoint3D(
        animPos,
        animZ,
        worldCenter,
        vpCenter,
        yaw,
        pitch,
        cameraZoom,
        cameraPan,
      );
      final baseRadius = switch (rawNode.type) {
        McpGraphNodeType.core => 30.0,
        McpGraphNodeType.mcp => 22.0,
        _ => 19.0,
      };
      final radiusIntro = rawNode.type == McpGraphNodeType.core
          ? (0.55 + 0.45 * intro)
          : (0.25 + 0.75 * intro);

      projected.add(
        McpProjectedNode(
          node: rawNode.copyWith(offset: p.screen),
          worldPos: worldPos,
          worldZ: worldZ,
          z: p.z,
          scale: p.scale,
          depth01: ((p.z + 180.0) / 360.0).clamp(0.0, 1.0),
          orbRadius: (baseRadius * p.scale * radiusIntro).clamp(4.0, 180.0),
          shockwave: body?.shockwave ?? 0.0,
          shockColor: body?.shockColor ?? rawNode.statusColor,
        ),
      );
    }

    projected.sort((a, b) => a.z.compareTo(b.z));
    return projected;
  }

  /// Convierte desplazamiento táctil en pantalla a delta espacial compensando rotación y zoom.
  static Offset screenDeltaToWorld(
    Offset delta,
    double yaw,
    double pitch,
    double totalScale,
  ) {
    final invS = 1.0 / totalScale.clamp(0.18, 10.0);
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    final wx = (delta.dx * cosY + delta.dy * sinP * sinY) * invS;
    final wy = (delta.dy * cosP) * invS;
    return Offset(wx, wy);
  }

  /// Normaliza una coordenada al rango UV `[0..1]` relativo al visor actual.
  static Offset toUv(Offset? p, Size viewportSize) {
    if (p == null || viewportSize.width <= 0 || viewportSize.height <= 0) {
      return const Offset(0.5, 0.5);
    }
    return Offset(
      (p.dx / viewportSize.width).clamp(0.0, 1.0),
      (p.dy / viewportSize.height).clamp(0.0, 1.0),
    );
  }
}
