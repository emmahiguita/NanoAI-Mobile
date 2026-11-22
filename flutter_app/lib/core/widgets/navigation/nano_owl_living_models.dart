import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Emociones disponibles para el personaje vivo de Nano (8 packs × 12 poses = 96).
enum NanoOwlEmotion {
  normal,
  feliz,
  enojado,
  sorprendido,
  enamorado,
  enamoradoNivel2,
  dormido,
  pensando,
}

/// Direcciones cardinales y diagonales sin zonas muertas para mirada y giro 3/4.
enum NanoOwlDirection {
  center('Centro', null),
  up('Arriba', -90.0),
  down('Abajo', 90.0),
  left('Izquierda', 180.0),
  right('Derecha', 0.0),
  upLeft('Arriba-Izq', -135.0),
  upRight('Arriba-Der', -45.0),
  downLeft('Abajo-Izq', 135.0),
  downRight('Abajo-Der', 45.0);

  const NanoOwlDirection(this.label, this._centerDeg);
  final String label;
  final double? _centerDeg;

  /// Clasifica un vector 2D [-1, 1] en octantes simétricos con histéresis radial
  /// y angular (±8°) para evitar rebotes bruscos en las fronteras de mirada.
  static NanoOwlDirection fromOffset(
    Offset v, {
    double deadzone = 0.22,
    NanoOwlDirection? previous,
  }) {
    final effectiveDeadzone =
        previous != null && previous != NanoOwlDirection.center
        ? deadzone * 0.72
        : deadzone;
    if (v.distance < effectiveDeadzone) return NanoOwlDirection.center;
    final deg = math.atan2(v.dy, v.dx) * (180.0 / math.pi);
    final prevCenter = previous?._centerDeg;
    if (prevCenter != null) {
      var diff = (deg - prevCenter).abs();
      if (diff > 180.0) diff = 360.0 - diff;
      if (diff < 30.5) return previous!;
    }
    if (deg >= -22.5 && deg < 22.5) return NanoOwlDirection.right;
    if (deg >= 22.5 && deg < 67.5) return NanoOwlDirection.downRight;
    if (deg >= 67.5 && deg < 112.5) return NanoOwlDirection.down;
    if (deg >= 112.5 && deg < 157.5) return NanoOwlDirection.downLeft;
    if (deg >= -67.5 && deg < -22.5) return NanoOwlDirection.upRight;
    if (deg >= -112.5 && deg < -67.5) return NanoOwlDirection.up;
    if (deg >= -157.5 && deg < -112.5) return NanoOwlDirection.upLeft;
    return NanoOwlDirection.left;
  }
}

/// Fuente de entrada ordenada por prioridad ascendente para arbitraje sin conflictos.
enum NanoOwlSignalSource { idle, appState, scroll, tabStrip, reaction, gesture }

/// Instantánea inmutable del estado emocional y vectorial del búho Nano.
class NanoOwlMotionSnapshot {
  const NanoOwlMotionSnapshot({
    this.emotion = NanoOwlEmotion.normal,
    this.lookVector = Offset.zero,
    this.source = NanoOwlSignalSource.idle,
    this.morphImpulse = 0.0,
    this.impulseNonce = 0,
    this.isListening = false,
    this.isProcessing = false,
    this.isSearchExpanded = false,
  });

  final NanoOwlEmotion emotion;
  final Offset lookVector;
  final NanoOwlSignalSource source;
  final double morphImpulse;
  final int impulseNonce;
  final bool isListening;
  final bool isProcessing;
  final bool isSearchExpanded;

  /// Dirección semántica actual calculada desde el vector de mirada.
  NanoOwlDirection get direction => NanoOwlDirection.fromOffset(lookVector);

  NanoOwlMotionSnapshot copyWith({
    NanoOwlEmotion? emotion,
    Offset? lookVector,
    NanoOwlSignalSource? source,
    double? morphImpulse,
    int? impulseNonce,
    bool? isListening,
    bool? isProcessing,
    bool? isSearchExpanded,
  }) {
    return NanoOwlMotionSnapshot(
      emotion: emotion ?? this.emotion,
      lookVector: lookVector ?? this.lookVector,
      source: source ?? this.source,
      morphImpulse: morphImpulse ?? this.morphImpulse,
      impulseNonce: impulseNonce ?? this.impulseNonce,
      isListening: isListening ?? this.isListening,
      isProcessing: isProcessing ?? this.isProcessing,
      isSearchExpanded: isSearchExpanded ?? this.isSearchExpanded,
    );
  }
}
