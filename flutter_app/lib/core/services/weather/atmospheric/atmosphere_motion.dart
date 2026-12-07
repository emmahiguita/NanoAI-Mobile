// atmosphere_motion.dart — Flujo de movimiento atmosférico por bloques (sin OpenCV).
//
// QUÉ HACE: Estima un campo denso de desplazamiento (u, v en píxeles por cuadro)
// entre dos mallas consecutivas de radar/satélite.
// CÓMO FUNCIONA: Búsqueda por bloques con diferencia absoluta (SAD), sesgo a cero
// para regiones sin textura, filtro de mediana y remuestreo bilineal del campo.
// POR QUÉ EXISTE: Dart puro, determinista y barato; base del nowcast por
// advección sin dependencias nativas ni modelos ML.

import 'dart:math' as math;
import 'dart:typed_data';

import 'atmosphere_grid.dart';
import 'atmosphere_motion_model.dart';

export 'atmosphere_motion_model.dart';

/// Estimador determinista de movimiento por coincidencia de bloques.
class AtmosphereMotionEstimator {
  const AtmosphereMotionEstimator({
    this.blockSize = 8,
    this.searchRadius = 6,
    this.minImprovement = 0.12,
  }) : assert(blockSize >= 4 && searchRadius >= 1);

  final int blockSize;
  final int searchRadius;

  /// Mejora relativa mínima frente al vector nulo para aceptar movimiento.
  final double minImprovement;

  /// Estima el movimiento entre [previous] y [current] (mismo tamaño).
  AtmosphereMotion estimate(AtmosphereGrid previous, AtmosphereGrid current) {
    if (previous.width != current.width ||
        previous.height != current.height) {
      throw ArgumentError('Las mallas deben tener el mismo tamaño.');
    }
    final w = previous.width;
    final h = previous.height;
    final bw = (w / blockSize).ceil();
    final bh = (h / blockSize).ceil();
    final blockU = Float64List(bw * bh);
    final blockV = Float64List(bw * bh);
    var movingBlocks = 0;

    for (var by = 0; by < bh; by++) {
      for (var bx = 0; bx < bw; bx++) {
        final x0 = bx * blockSize;
        final y0 = by * blockSize;
        final x1 = math.min(x0 + blockSize, w);
        final y1 = math.min(y0 + blockSize, h);
        final zeroSad = _sad(previous, current, x0, y0, x1, y1, 0, 0);
        var bestSad = zeroSad;
        var bestU = 0;
        var bestV = 0;
        for (var dy = -searchRadius; dy <= searchRadius; dy++) {
          for (var dx = -searchRadius; dx <= searchRadius; dx++) {
            if (dx == 0 && dy == 0) continue;
            final sad = _sad(previous, current, x0, y0, x1, y1, dx, dy);
            if (sad >= bestSad) continue;
            bestSad = sad;
            bestU = dx;
            bestV = dy;
          }
        }
        final improvement = zeroSad <= 1e-9 ? 0.0 : 1 - (bestSad / zeroSad);
        if (improvement < minImprovement) {
          continue;
        }
        blockU[by * bw + bx] = bestU.toDouble();
        blockV[by * bw + bx] = bestV.toDouble();
        movingBlocks++;
      }
    }

    _medianSmooth(blockU, bw, bh);
    _medianSmooth(blockV, bw, bh);
    final (u, v) = _upsample(blockU, blockV, bw, bh, w, h);
    return AtmosphereMotion(
      width: w,
      height: h,
      uValues: u,
      vValues: v,
      confidence: bw * bh == 0 ? 0 : movingBlocks / (bw * bh),
    );
  }

  /// SAD normalizada entre dos bloques desplazados, con borde cero.
  double _sad(
    AtmosphereGrid a,
    AtmosphereGrid b,
    int x0,
    int y0,
    int x1,
    int y1,
    int dx,
    int dy,
  ) {
    var total = 0.0;
    var count = 0;
    for (var y = y0; y < y1; y++) {
      final sy = y + dy;
      if (sy < 0 || sy >= a.height) continue;
      for (var x = x0; x < x1; x++) {
        final sx = x + dx;
        if (sx < 0 || sx >= a.width) continue;
        total += (a.at(x, y) - b.at(sx, sy)).abs();
        count++;
      }
    }
    return count == 0 ? 0 : total / count;
  }

  /// Mediana 3×3 por componente para eliminar bloques aislados erróneos.
  void _medianSmooth(Float64List field, int bw, int bh) {
    if (bw < 3 || bh < 3) return;
    final copy = Float64List.fromList(field);
    final window = Float64List(9);
    for (var y = 1; y < bh - 1; y++) {
      for (var x = 1; x < bw - 1; x++) {
        var n = 0;
        for (var ky = -1; ky <= 1; ky++) {
          for (var kx = -1; kx <= 1; kx++) {
            window[n++] = copy[(y + ky) * bw + (x + kx)];
          }
        }
        field[y * bw + x] = _median9(window, n);
      }
    }
  }

  double _median9(Float64List values, int count) {
    // n ≤ 9: inserción directa, sin asignaciones.
    for (var i = 1; i < count; i++) {
      final key = values[i];
      var j = i - 1;
      while (j >= 0 && values[j] > key) {
        values[j + 1] = values[j];
        j--;
      }
      values[j + 1] = key;
    }
    return values[count ~/ 2];
  }

  /// Reparte los vectores de bloque en cada píxel con interpolación bilineal.
  (Float64List, Float64List) _upsample(
    Float64List blockU,
    Float64List blockV,
    int bw,
    int bh,
    int w,
    int h,
  ) {
    final u = Float64List(w * h);
    final v = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      final by = ((y + 0.5) / blockSize - 0.5)
          .clamp(0.0, (bh - 1).toDouble())
          .toDouble();
      final y0 = by.floor();
      final y1 = math.min(y0 + 1, bh - 1);
      final fy = by - y0;
      for (var x = 0; x < w; x++) {
        final bx = ((x + 0.5) / blockSize - 0.5)
            .clamp(0.0, (bw - 1).toDouble())
            .toDouble();
        final x0 = bx.floor();
        final x1 = math.min(x0 + 1, bw - 1);
        final fx = bx - x0;
        final i = y * w + x;
        u[i] = _mix(blockU, bw, x0, x1, y0, y1, fx, fy);
        v[i] = _mix(blockV, bw, x0, x1, y0, y1, fx, fy);
      }
    }
    return (u, v);
  }

  double _mix(
    Float64List field,
    int bw,
    int x0,
    int x1,
    int y0,
    int y1,
    double fx,
    double fy,
  ) {
    final top = field[y0 * bw + x0] * (1 - fx) + field[y0 * bw + x1] * fx;
    final bottom = field[y1 * bw + x0] * (1 - fx) + field[y1 * bw + x1] * fx;
    return top * (1 - fy) + bottom * fy;
  }
}
