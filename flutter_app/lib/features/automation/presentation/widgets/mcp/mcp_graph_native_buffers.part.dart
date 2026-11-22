part of 'mcp_graph_native_ffi.dart';

typedef _NanoGraphStep3DC =
    Float Function(
      Int32 nodeCount,
      Pointer<Float> posXyz,
      Pointer<Float> velXyz,
      Pointer<Float> anchorXyz,
      Pointer<Float> mass,
      Pointer<Uint8> flags,
      Int32 edgeCount,
      Pointer<Int32> edgeFrom,
      Pointer<Int32> edgeTo,
      Pointer<Float> params,
    );

typedef _NanoGraphStep3DDart =
    double Function(
      int nodeCount,
      Pointer<Float> posXyz,
      Pointer<Float> velXyz,
      Pointer<Float> anchorXyz,
      Pointer<Float> mass,
      Pointer<Uint8> flags,
      int edgeCount,
      Pointer<Int32> edgeFrom,
      Pointer<Int32> edgeTo,
      Pointer<Float> params,
    );

/// Pool reutilizable de punteros FFI para evitar asignaciones en el bucle 60/120Hz.
final class _NativePhysicsBuffers {
  Pointer<Float>? pos;
  Pointer<Float>? vel;
  Pointer<Float>? anchor;
  Pointer<Float>? mass;
  Pointer<Uint8>? flags;
  Pointer<Float>? params;
  Pointer<Int32>? edgeFrom;
  Pointer<Int32>? edgeTo;

  int _nodeCapacity = 0;
  int _edgeCapacity = 0;

  void ensureParams() {
    params ??= calloc<Float>(6);
  }

  void ensureNodes(int requiredNodes) {
    if (requiredNodes <= _nodeCapacity) return;
    freeNodes();
    final cap = requiredNodes < 32 ? 32 : requiredNodes * 2;
    pos = calloc<Float>(cap * 3);
    vel = calloc<Float>(cap * 3);
    anchor = calloc<Float>(cap * 3);
    mass = calloc<Float>(cap);
    flags = calloc<Uint8>(cap);
    _nodeCapacity = cap;
  }

  void ensureEdges(int requiredEdges) {
    if (requiredEdges <= _edgeCapacity || requiredEdges == 0) return;
    freeEdges();
    final cap = requiredEdges < 32 ? 32 : requiredEdges * 2;
    edgeFrom = calloc<Int32>(cap);
    edgeTo = calloc<Int32>(cap);
    _edgeCapacity = cap;
  }

  void freeNodes() {
    for (final p in [pos, vel, anchor, mass]) {
      if (p != null) calloc.free(p);
    }
    if (flags != null) calloc.free(flags!);
    pos = null;
    vel = null;
    anchor = null;
    mass = null;
    flags = null;
    _nodeCapacity = 0;
  }

  void freeEdges() {
    if (edgeFrom != null) calloc.free(edgeFrom!);
    if (edgeTo != null) calloc.free(edgeTo!);
    edgeFrom = null;
    edgeTo = null;
    _edgeCapacity = 0;
  }

  void freeAll() {
    freeNodes();
    freeEdges();
    if (params != null) {
      calloc.free(params!);
      params = null;
    }
  }
}
