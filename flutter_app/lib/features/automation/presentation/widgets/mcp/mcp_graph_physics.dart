/// Motor de simulación física 3D híbrido (C++20 NDK vía FFI + fallback Dart).
///
/// Distribuye la constelación en estratos esféricos 3D `[-150, +150]` usando el
/// nodo raíz en `Z = 0` como pivote orbital y sincroniza el núcleo nativo FFI.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'mcp_graph_components.dart';
import 'mcp_graph_native_ffi.dart';

part 'mcp_graph_physics_body.part.dart';
part 'mcp_graph_physics_forces.part.dart';

/// Simulador de partículas 3D con auto-reposo y liberación limpia de buffers FFI.
class McpGraphPhysicsEngine {
  static const double _padX = 72.0;
  static const double _padY = 72.0;

  final McpGraphNativeBridge _native = McpGraphNativeBridge();
  final Map<String, McpPhysicsBody> bodies = {};
  List<({String from, String to})> _springs = const [];
  Size _bounds = const Size(720, 720);
  bool freeMode = false;
  bool _awake = false;

  bool get isNativeCppActive => _native.isAvailable;
  bool get isAwake => _awake;

  void dispose() => _native.dispose();

  /// Sincroniza la topología asignando profundidad esférica 3D equilibrada.
  void syncTopology(
    List<McpGraphNode> nodes,
    List<McpGraphEdge> edges,
    Size bounds,
  ) {
    _bounds = bounds;
    final activeIds = <String>{};
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      activeIds.add(node.id);
      // Raíz en Z=0 como centro giroscópico; satélites alternan estratos 3D sin apilarse
      final sign = i.isOdd ? 1.0 : -1.0;
      final stratumZ = (i == 0 || node.type == McpGraphNodeType.core)
          ? 0.0
          : sign * (52.0 + 52.0 * math.sin(i * 1.6180339).abs());
      final existing = bodies[node.id];
      if (existing != null) {
        existing.anchor = node.offset;
      } else {
        bodies[node.id] = McpPhysicsBody(
          id: node.id,
          position: _clampToBounds(node.offset),
          anchor: node.offset,
          restZ: stratumZ,
          phaseSeed: _hashSeed(node.id),
          mass: (i == 0 || node.type == McpGraphNodeType.core) ? 1.8 : 1.0,
        );
      }
    }
    bodies.removeWhere((id, _) => !activeIds.contains(id));
    _springs = [for (final e in edges) (from: e.from, to: e.to)];
    _awake = bodies.isNotEmpty;
  }

  double _hashSeed(String id) {
    var acc = 0;
    for (final unit in id.codeUnits) {
      acc = (acc * 31 + unit) & 0x7fffffff;
    }
    return (acc % 6283) / 1000.0;
  }

  /// Converge X/Y/Z al instante para entornos con animaciones desactivadas.
  void settleInstantly() {
    for (final body in bodies.values) {
      body.position = _clampToBounds(body.anchor);
      body.velocity = Offset.zero;
      body.z = body.restZ;
      body.targetZ = body.restZ;
      body.zVelocity = 0.0;
      body.shockwave = 0.0;
    }
    _awake = false;
  }

  void beginDrag(String id) {
    final body = bodies[id];
    if (body == null) return;
    body.pinned = true;
    body.velocity = Offset.zero;
    body.targetZ = (body.restZ + 65.0).clamp(-150.0, 150.0);
    _awake = true;
  }

  void updateDrag(String id, Offset delta) {
    final body = bodies[id];
    if (body == null) return;
    body.position = _clampToBounds(body.position + delta);
    _awake = true;
  }

  void endDrag(String id, Offset pixelsPerSecond) {
    final body = bodies[id];
    if (body == null) return;
    body.pinned = false;
    body.targetZ = body.restZ;
    final scaled = pixelsPerSecond * 0.25;
    final speed = scaled.distance;
    body.velocity = speed > 550.0 ? scaled * (550.0 / speed) : scaled;
    _awake = true;
  }

  /// Dispara onda expansiva, salto suave en Z e impulso radial contenido.
  void triggerShockwave(String nodeId, Color color, {double impulse = 28.0}) {
    final source = bodies[nodeId];
    if (source == null) return;
    source.shockwave = 0.01;
    source.shockColor = color;
    if (!source.pinned) source.zVelocity += 85.0;
    for (final s in _springs) {
      final neighborId =
          s.from == nodeId ? s.to : (s.to == nodeId ? s.from : null);
      if (neighborId == null) continue;
      final neighbor = bodies[neighborId];
      if (neighbor == null || neighbor.pinned) continue;
      final delta = neighbor.position - source.position;
      final dist = delta.distance;
      final dir = dist > 0.1 ? delta / dist : const Offset(0.7, 0.7);
      neighbor.velocity += dir * (impulse / neighbor.mass);
    }
    _awake = true;
  }

  void resetToAnchors() {
    freeMode = false;
    for (final body in bodies.values) {
      body.pinned = false;
      body.targetZ = body.restZ;
      body.zVelocity = 0.0;
      body.velocity = (body.anchor - body.position) * 4.0;
    }
    _awake = true;
  }

  /// Avanza un paso de integración usando C++20 NDK cuando está disponible.
  bool step(double dtSeconds, {double timeSec = 0.0, double liveEnergy = 0.0}) {
    final hasMotion = bodies.values.any(
      (b) => b.shockwave > 0 || b.pinned || (b.targetZ - b.z).abs() > 0.25,
    );
    if (!_awake && !hasMotion && liveEnergy <= 0.05) return false;

    final dt = dtSeconds.clamp(0.001, 0.033);
    final list = bodies.values.toList(growable: false);
    if (list.isEmpty) return false;

    if (_native.isAvailable) {
      final nativeAwake = _tryNativeStep(list, dt, timeSec, liveEnergy);
      if (nativeAwake != null) {
        _awake = nativeAwake;
        return _awake;
      }
    }

    final forces = _accumulateForces(list);
    _awake = _integrateBodies(list, forces, dt, timeSec, liveEnergy);
    return _awake;
  }

  Offset _clampToBounds(Offset p) {
    final maxX = math.max(_padX, _bounds.width - _padX);
    final maxY = math.max(_padY, _bounds.height - _padY);
    return Offset(p.dx.clamp(_padX, maxX), p.dy.clamp(_padY, maxY));
  }
}
