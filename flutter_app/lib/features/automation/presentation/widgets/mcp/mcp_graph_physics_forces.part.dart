part of 'mcp_graph_physics.dart';

/// Solver Dart 3D calibrado de forma idéntica al núcleo nativo C++20.
extension _McpPhysicsSolver on McpGraphPhysicsEngine {
  static const double _minRestLen = 90.0;
  static const double _maxRestLen = 380.0;
  static const double _coulombQ = 65000.0;
  static const double _softening = 2400.0;
  static const double _cutoffSq = 155.0 * 155.0;
  static const double _maxSpeed = 720.0;

  bool _advanceShockwaves(List<McpPhysicsBody> list, double dt) {
    var activeWave = false;
    for (final b in list) {
      if (b.shockwave > 0.0) {
        b.shockwave += dt * 1.45;
        if (b.shockwave >= 1.0) {
          b.shockwave = 0.0;
        } else {
          activeWave = true;
        }
      }
    }
    return activeWave;
  }

  /// Acumula resortes 3D basados en distancia entre anclas y anti-colisión corta.
  List<List<double>> _accumulateForces(List<McpPhysicsBody> list) {
    final forces = List<List<double>>.generate(
      list.length,
      (_) => [0.0, 0.0, 0.0],
      growable: false,
    );
    final indexById = {for (var i = 0; i < list.length; i++) list[i].id: i};
    final kSpring = freeMode ? 2.4 : 1.8;

    for (final s in _springs) {
      final ia = indexById[s.from];
      final ib = indexById[s.to];
      if (ia == null || ib == null) continue;
      final a = list[ia];
      final b = list[ib];
      final dx = b.position.dx - a.position.dx;
      final dy = b.position.dy - a.position.dy;
      final dz = b.z - a.z;
      final dist = math.sqrt(dx * dx + dy * dy + dz * dz);
      if (dist < 0.001) continue;

      final adx = b.anchor.dx - a.anchor.dx;
      final ady = b.anchor.dy - a.anchor.dy;
      final adz = b.targetZ - a.targetZ;
      final restLen = math.sqrt(adx * adx + ady * ady + adz * adz).clamp(
        _minRestLen,
        _maxRestLen,
      );
      final mag = kSpring * (dist - restLen) / dist;
      forces[ia][0] += dx * mag;
      forces[ia][1] += dy * mag;
      forces[ia][2] += dz * mag;
      forces[ib][0] -= dx * mag;
      forces[ib][1] -= dy * mag;
      forces[ib][2] -= dz * mag;
    }

    for (var i = 0; i < list.length; i++) {
      final a = list[i];
      for (var j = i + 1; j < list.length; j++) {
        final b = list[j];
        final dx = a.position.dx - b.position.dx;
        final dy = a.position.dy - b.position.dy;
        final dz = a.z - b.z;
        final d2 = dx * dx + dy * dy + dz * dz;
        if (d2 > _cutoffSq) continue;
        final mag = _coulombQ / (d2 + _softening);
        final dist = math.sqrt(d2);
        final nx = dist > 0.001 ? dx / dist : 0.85;
        final ny = dist > 0.001 ? dy / dist : 0.42;
        final nz = dist > 0.001 ? dz / dist : 0.30;
        forces[i][0] += nx * mag;
        forces[i][1] += ny * mag;
        forces[i][2] += nz * mag;
        forces[j][0] -= nx * mag;
        forces[j][1] -= ny * mag;
        forces[j][2] -= nz * mag;
      }
    }
    return forces;
  }

  /// Integra posiciones X/Y/Z con amortiguación fluida 0.89 y rebote suave.
  bool _integrateBodies(
    List<McpPhysicsBody> list,
    List<List<double>> forces,
    double dt,
    double timeSec,
    double liveEnergy,
  ) {
    final damping = math.pow(0.89, dt * 60).toDouble();
    final activeWave = _advanceShockwaves(list, dt);
    final turbAmp = 18.0 * liveEnergy.clamp(0.0, 1.0);
    var totalKinetic = 0.0;
    var activeZ = false;

    for (var i = 0; i < list.length; i++) {
      final b = list[i];
      final invM = 1.0 / math.max(0.2, b.mass);
      final zAccel = (b.targetZ - b.z) * 10.0;
      final zForce = b.pinned ? 0.0 : forces[i][2] * invM;
      b.zVelocity = (b.zVelocity + (zAccel + zForce) * dt) * damping;
      b.z = (b.z + b.zVelocity * dt).clamp(-150.0, 150.0);
      if ((b.targetZ - b.z).abs() > 0.25 || b.zVelocity.abs() > 0.5) {
        activeZ = true;
      }
      if (b.pinned) continue;

      final kHome = b.id == 'core' ? 5.5 : (freeMode ? 0.35 : 2.6);
      var fx = forces[i][0] + (b.anchor.dx - b.position.dx) * kHome;
      var fy = forces[i][1] + (b.anchor.dy - b.position.dy) * kHome;
      if (turbAmp > 0.35) {
        fx += turbAmp * math.cos(b.position.dy * 0.011 + timeSec * 1.3);
        fy += turbAmp * math.sin(b.position.dx * 0.011 + timeSec * 1.1);
      }

      var vx = (b.velocity.dx + fx * invM * dt) * damping;
      var vy = (b.velocity.dy + fy * invM * dt) * damping;
      final speed = math.sqrt(vx * vx + vy * vy);
      if (speed > _maxSpeed) {
        vx *= _maxSpeed / speed;
        vy *= _maxSpeed / speed;
      }

      final nextPos = Offset(b.position.dx + vx * dt, b.position.dy + vy * dt);
      final clamped = _clampToBounds(nextPos);
      if (clamped.dx != nextPos.dx) vx = -vx * 0.30;
      if (clamped.dy != nextPos.dy) vy = -vy * 0.30;
      b.position = clamped;
      b.velocity = Offset(vx, vy);
      totalKinetic += 0.5 * b.mass * (vx * vx + vy * vy + b.zVelocity * b.zVelocity);
    }

    if (totalKinetic < 0.25 &&
        !activeZ &&
        !activeWave &&
        liveEnergy <= 0.05 &&
        !list.any((b) => b.pinned)) {
      for (final b in list) {
        b.velocity = Offset.zero;
        b.zVelocity = 0.0;
      }
      return false;
    }
    return true;
  }

  /// Ejecuta el paso FFI nativo en C++20 y sincroniza ondas de choque locales.
  bool? _tryNativeStep(
    List<McpPhysicsBody> list,
    double dt,
    double timeSec,
    double liveEnergy,
  ) {
    final indexById = {for (var i = 0; i < list.length; i++) list[i].id: i};
    final edgeIndices = [
      for (final s in _springs)
        if (indexById.containsKey(s.from) && indexById.containsKey(s.to))
          (from: indexById[s.from]!, to: indexById[s.to]!),
    ];
    final kinetic = _native.step3D(
      bodies: list,
      edgeIndices: edgeIndices,
      dt: dt,
      bounds: _bounds,
      freeMode: freeMode,
      timeSec: timeSec,
      liveEnergy: liveEnergy,
    );
    if (kinetic == null) return null;
    final activeWave = _advanceShockwaves(list, dt);
    final activeZ = list.any((b) => (b.targetZ - b.z).abs() > 0.25);
    return kinetic >= 0.25 ||
        activeWave ||
        activeZ ||
        liveEnergy > 0.05 ||
        list.any((b) => b.pinned);
  }
}
