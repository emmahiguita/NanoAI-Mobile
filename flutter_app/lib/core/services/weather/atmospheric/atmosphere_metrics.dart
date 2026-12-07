// atmosphere_metrics.dart — Validación objetiva del nowcast (AMS/ECMWF).
//
// QUÉ HACE: Calcula tablas de contingencia y puntajes estándar sobre mallas:
// POD, FAR, CSI, sesgo, MAE, RMSE, Brier, IoU y FSS.
// CÓMO FUNCIONA: Operaciones puramente numéricas sobre `AtmosphereGrid`; el
// umbral binario se declara explícitamente para cada llamada.
// POR QUÉ EXISTE: Sin métricas reproducibles no se puede afirmar que un
// pronóstico supera la persistencia ni comparar versiones del motor.

import 'dart:math' as math;
import 'dart:typed_data';

import 'atmosphere_grid.dart';

/// Conteos de la tabla de contingencia binaria (AMS Glossary).
class ContingencyTable {
  const ContingencyTable({
    required this.hits,
    required this.misses,
    required this.falseAlarms,
  });

  final int hits;
  final int misses;
  final int falseAlarms;

  /// Probabilidad de detección: A / (A + C).
  double get pod => _safe(hits, hits + misses);

  /// Proporción de falsas alarmas: B / (A + B).
  double get far => _safe(falseAlarms, hits + falseAlarms);

  /// Critical Success Index: A / (A + B + C).
  double get csi => _safe(hits, hits + misses + falseAlarms);

  /// Sesgo de frecuencia: (A + B) / (A + C). 1 = sin sesgo.
  double get bias => _safe(hits + falseAlarms, hits + misses);

  static double _safe(int numerator, int denominator) =>
      denominator == 0 ? double.nan : numerator / denominator;
}

/// Puntajes de habilidad para pronósticos deterministas y probabilísticos.
abstract final class AtmosphereSkill {
  /// Tabla de contingencia comparando dos mallas con el mismo umbral.
  static ContingencyTable contingency(
    AtmosphereGrid forecast,
    AtmosphereGrid observed,
    double threshold,
  ) {
    _assertSameSize(forecast, observed);
    var hits = 0;
    var misses = 0;
    var falseAlarms = 0;
    for (var i = 0; i < forecast.values.length; i++) {
      final predicted = forecast.values[i] >= threshold;
      final actual = observed.values[i] >= threshold;
      if (predicted && actual) {
        hits++;
      } else if (!predicted && actual) {
        misses++;
      } else if (predicted && !actual) {
        falseAlarms++;
      }
    }
    return ContingencyTable(
      hits: hits,
      misses: misses,
      falseAlarms: falseAlarms,
    );
  }

  /// Índice de solapamiento: área de intersección / área de unión.
  static double iou(
    AtmosphereGrid forecast,
    AtmosphereGrid observed,
    double threshold,
  ) {
    final table = contingency(forecast, observed, threshold);
    final union = table.hits + table.misses + table.falseAlarms;
    return union == 0 ? double.nan : table.hits / union;
  }

  /// Error absoluto medio entre dos mallas (mismas unidades).
  static double mae(AtmosphereGrid forecast, AtmosphereGrid observed) {
    _assertSameSize(forecast, observed);
    var total = 0.0;
    for (var i = 0; i < forecast.values.length; i++) {
      total += (forecast.values[i] - observed.values[i]).abs();
    }
    return forecast.values.isEmpty ? 0 : total / forecast.values.length;
  }

  /// Raíz del error cuadrático medio.
  static double rmse(AtmosphereGrid forecast, AtmosphereGrid observed) {
    _assertSameSize(forecast, observed);
    var total = 0.0;
    for (var i = 0; i < forecast.values.length; i++) {
      final diff = forecast.values[i] - observed.values[i];
      total += diff * diff;
    }
    return forecast.values.isEmpty ? 0 : math.sqrt(total / forecast.values.length);
  }

  /// Brier: E[(p − o)²] con p∈[0,1] y o binario derivado de [threshold].
  static double brier(
    AtmosphereGrid probability,
    AtmosphereGrid observed,
    double threshold,
  ) {
    _assertSameSize(probability, observed);
    var total = 0.0;
    for (var i = 0; i < probability.values.length; i++) {
      final p = probability.values[i].clamp(0.0, 1.0);
      final o = observed.values[i] >= threshold ? 1.0 : 0.0;
      total += (p - o) * (p - o);
    }
    return probability.values.isEmpty ? 0 : total / probability.values.length;
  }

  /// Fractions Skill Score con vecindad cuadrada (ventana impar).
  static double fss(
    AtmosphereGrid forecast,
    AtmosphereGrid observed,
    double threshold, {
    int window = 5,
  }) {
    _assertSameSize(forecast, observed);
    final size = window < 3 ? 3 : (window.isEven ? window + 1 : window);
    final f = _fractions(forecast, threshold, size);
    final o = _fractions(observed, threshold, size);
    var numerator = 0.0;
    var denominator = 0.0;
    for (var i = 0; i < f.length; i++) {
      final diff = f[i] - o[i];
      numerator += diff * diff;
      denominator += f[i] * f[i] + o[i] * o[i];
    }
    if (denominator <= 1e-12) return double.nan;
    return 1 - numerator / denominator;
  }

  /// Cobertura local (fracción) del evento binario en cada ventana.
  static Float64List _fractions(
    AtmosphereGrid grid,
    double threshold,
    int size,
  ) {
    final w = grid.width;
    final h = grid.height;
    final integral = Float64List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      var rowSum = 0.0;
      for (var x = 0; x < w; x++) {
        rowSum += grid.at(x, y) >= threshold ? 1 : 0;
        integral[(y + 1) * (w + 1) + (x + 1)] =
            integral[y * (w + 1) + (x + 1)] + rowSum;
      }
    }
    final radius = size ~/ 2;
    final out = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - radius);
      final y1 = math.min(h - 1, y + radius);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - radius);
        final x1 = math.min(w - 1, x + radius);
        final area = (x1 - x0 + 1) * (y1 - y0 + 1);
        final total = integral[(y1 + 1) * (w + 1) + (x1 + 1)] -
            integral[y0 * (w + 1) + (x1 + 1)] -
            integral[(y1 + 1) * (w + 1) + x0] +
            integral[y0 * (w + 1) + x0];
        out[y * w + x] = area == 0 ? 0 : total / area;
      }
    }
    return out;
  }

  static void _assertSameSize(AtmosphereGrid a, AtmosphereGrid b) {
    if (a.width != b.width || a.height != b.height) {
      throw ArgumentError('Las mallas deben coincidir en tamaño.');
    }
  }
}
