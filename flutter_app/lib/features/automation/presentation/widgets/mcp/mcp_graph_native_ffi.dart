/// Puente FFI zero-copy entre el canvas Flutter y el núcleo C++20 `libnanoshell.so`.
///
/// Reutiliza buffers nativos alineados para evitar asignaciones por cuadro.
/// Si la librería nativa no contiene el símbolo o corre en plataforma no Android,
/// degrada limpiamente a `isAvailable == false` usando el solver Dart equivalente.
library;

import 'dart:ffi' hide Size;
import 'dart:io' show Platform;
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'mcp_graph_physics.dart';

part 'mcp_graph_native_buffers.part.dart';

/// Puente nativo reutilizable con limpieza garantizada de memoria FFI.
class McpGraphNativeBridge {
  McpGraphNativeBridge() {
    _tryLoad();
  }

  final _NativePhysicsBuffers _buf = _NativePhysicsBuffers();
  _NanoGraphStep3DDart? _stepFn;
  bool _disposed = false;

  bool get isAvailable => !_disposed && _stepFn != null;

  void _tryLoad() {
    try {
      if (!Platform.isAndroid) return;
      final lib = DynamicLibrary.open('libnanoshell.so');
      _stepFn = lib.lookupFunction<_NanoGraphStep3DC, _NanoGraphStep3DDart>(
        'nano_graph_step_3d',
      );
      _buf.ensureParams();
    } on Object {
      _stepFn = null;
    }
  }

  /// Ejecuta un paso C++20 in-place sobre [bodies] y devuelve energía cinética.
  double? step3D({
    required List<McpPhysicsBody> bodies,
    required List<({int from, int to})> edgeIndices,
    required double dt,
    required Size bounds,
    required bool freeMode,
    required double timeSec,
    required double liveEnergy,
  }) {
    final fn = _stepFn;
    if (_disposed || fn == null || bodies.isEmpty) return null;

    _buf.ensureNodes(bodies.length);
    _buf.ensureEdges(edgeIndices.length);

    final pos = _buf.pos!;
    final vel = _buf.vel!;
    final anchor = _buf.anchor!;
    final mass = _buf.mass!;
    final flags = _buf.flags!;
    final params = _buf.params!;

    for (var i = 0; i < bodies.length; i++) {
      final b = bodies[i];
      final idx = i * 3;
      pos[idx] = b.position.dx;
      pos[idx + 1] = b.position.dy;
      pos[idx + 2] = b.z;
      vel[idx] = b.velocity.dx;
      vel[idx + 1] = b.velocity.dy;
      vel[idx + 2] = b.zVelocity;
      anchor[idx] = b.anchor.dx;
      anchor[idx + 1] = b.anchor.dy;
      anchor[idx + 2] = b.targetZ;
      mass[i] = b.mass;
      flags[i] = (b.pinned ? 1 : 0) | (b.id == 'core' ? 2 : 0);
    }

    for (var e = 0; e < edgeIndices.length; e++) {
      _buf.edgeFrom![e] = edgeIndices[e].from;
      _buf.edgeTo![e] = edgeIndices[e].to;
    }

    params[0] = dt;
    params[1] = bounds.width;
    params[2] = bounds.height;
    params[3] = freeMode ? 1.0 : 0.0;
    params[4] = timeSec;
    params[5] = liveEnergy;

    final kinetic = fn(
      bodies.length,
      pos,
      vel,
      anchor,
      mass,
      flags,
      edgeIndices.length,
      _buf.edgeFrom ?? nullptr,
      _buf.edgeTo ?? nullptr,
      params,
    );

    for (var i = 0; i < bodies.length; i++) {
      final b = bodies[i];
      final idx = i * 3;
      b.position = Offset(pos[idx], pos[idx + 1]);
      b.z = pos[idx + 2];
      b.velocity = Offset(vel[idx], vel[idx + 1]);
      b.zVelocity = vel[idx + 2];
    }

    return kinetic;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stepFn = null;
    _buf.freeAll();
  }
}
