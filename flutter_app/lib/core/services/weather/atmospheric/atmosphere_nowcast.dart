// atmosphere_nowcast.dart — Motor de nowcast determinista por advección.
//
// QUÉ HACE: Toma una secuencia corta de mallas (radar/satélite), estima el
// movimiento entre las dos últimas y extrapola pasos futuros conservando masa.
// CÓMO FUNCIONA: Semi-Lagrangiano con muestreo bilineal, factor de paso
// configurable, decaimiento opcional y reescalado para conservar el total.
// POR QUÉ EXISTE: Es la línea base física y reproducible (supera a persistencia)
// antes de añadir ensambles, Z–R calibrado o modelos de IA.

import 'dart:typed_data';

import 'atmosphere_grid.dart';
import 'atmosphere_motion.dart';

/// Parámetros del pronóstico inmediato.
class AtmosphereNowcastConfig {
  const AtmosphereNowcastConfig({
    this.steps = 3,
    this.interval = const Duration(minutes: 5),
    this.threshold = 1.0,
    this.decayPerStep = 0.0,
    this.conserveMass = true,
    this.maxSteps = 12,
  }) : assert(steps > 0 && steps <= maxSteps),
       assert(decayPerStep >= 0 && decayPerStep < 1);

  /// Número de pasos futuros a generar.
  final int steps;

  /// Intervalo real entre cuadros consecutivos.
  final Duration interval;

  /// Umbral del evento para cobertura (mm/h o intensidad relativa).
  final double threshold;

  /// Pérdida de intensidad por paso (0 = conserva, 0.2 = −20% por paso).
  final double decayPerStep;

  /// Reimpone el total de la malla de origen tras cada advección.
  final bool conserveMass;

  /// Tope de seguridad para no generar pronósticos desmedidos.
  final int maxSteps;
}

/// Un paso de pronóstico con su instante estimado.
class AtmosphereNowcastFrame {
  const AtmosphereNowcastFrame({
    required this.step,
    required this.time,
    required this.grid,
  });

  final int step;
  final DateTime time;
  final AtmosphereGrid grid;

  /// Fracción del dominio por encima del umbral de la configuración.
  double fractionAbove(double threshold) => grid.fractionAbove(threshold);
}

/// Resultado completo del nowcast.
class AtmosphereNowcast {
  const AtmosphereNowcast({
    required this.issuedAt,
    required this.motion,
    required this.frames,
    required this.threshold,
  });

  final DateTime issuedAt;
  final AtmosphereMotion motion;
  final List<AtmosphereNowcastFrame> frames;
  final double threshold;

  /// Malla del último paso (null si no se generó ninguno).
  AtmosphereGrid? get last => frames.isEmpty ? null : frames.last.grid;

  /// Cobertura final del evento en el último paso.
  double get finalCoverage =>
      frames.isEmpty ? 0 : frames.last.grid.fractionAbove(threshold);
}

/// Motor determinista de extrapolación.
class AtmosphereNowcastEngine {
  const AtmosphereNowcastEngine({
    this.motionEstimator = const AtmosphereMotionEstimator(),
  });

  final AtmosphereMotionEstimator motionEstimator;

  /// Ejecuta el nowcast; exige al menos dos cuadros con el mismo tamaño.
  AtmosphereNowcast run({
    required List<AtmosphereGrid> history,
    AtmosphereNowcastConfig config = const AtmosphereNowcastConfig(),
    DateTime? issuedAt,
  }) {
    if (history.length < 2) {
      throw ArgumentError('Se necesitan al menos dos cuadros de historial.');
    }
    final previous = history[history.length - 2];
    final current = history.last;
    final motion = motionEstimator.estimate(previous, current);
    final baseTime = issuedAt ?? DateTime.now().toUtc();
    final frames = <AtmosphereNowcastFrame>[];
    var grid = current;
    for (var step = 1; step <= config.steps; step++) {
      grid = _advectOnce(grid, motion, config);
      frames.add(
        AtmosphereNowcastFrame(
          step: step,
          time: baseTime.add(config.interval * step),
          grid: grid,
        ),
      );
    }
    return AtmosphereNowcast(
      issuedAt: baseTime,
      motion: motion,
      frames: frames,
      threshold: config.threshold,
    );
  }

  /// Un paso semi-Lagrangiano con muestreo bilineal y conservación de masa.
  AtmosphereGrid _advectOnce(
    AtmosphereGrid source,
    AtmosphereMotion motion,
    AtmosphereNowcastConfig config,
  ) {
    final w = source.width;
    final h = source.height;
    final out = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        // El píxel destino toma el valor que viaja desde atrás.
        final srcX = x - motion.u[i];
        final srcY = y - motion.v[i];
        out[i] = source.sample(srcX, srcY);
      }
    }
    final warped = AtmosphereGrid(
      width: w,
      height: h,
      values: out,
      valid: source.valid,
    );
    if (config.conserveMass) _restoreMass(warped, source.sum);
    if (config.decayPerStep > 0) {
      final factor = 1 - config.decayPerStep;
      for (var i = 0; i < out.length; i++) {
        out[i] *= factor;
      }
    }
    return warped;
  }

  /// Reescala la malla para no crear o destruir precipitación al muestrear.
  void _restoreMass(AtmosphereGrid grid, double targetSum) {
    final current = grid.sum;
    if (targetSum <= 1e-9 || current <= 1e-9) return;
    final scale = targetSum / current;
    if (!scale.isFinite || (scale - 1).abs() < 1e-6) return;
    for (var i = 0; i < grid.values.length; i++) {
      grid.values[i] = grid.values[i] * scale;
    }
  }
}
