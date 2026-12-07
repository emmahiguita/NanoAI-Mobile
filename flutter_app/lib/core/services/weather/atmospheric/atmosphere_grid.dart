// atmosphere_grid.dart — Malla numérica y conversiones físicas del motor atmosférico.
//
// QUÉ HACE: Representa un campo 2D regular (reflectividad dBZ o intensidad) con
// muestreo bilineal y utilidades de máscara; incluye la relación Z–R.
// CÓMO FUNCIONA: `Float64List` fila por fila, sin dependencias de Flutter para
// poder ejecutarse en escritorio, móvil o pruebas de consola.
// POR QUÉ EXISTE: Separa el dato del algoritmo (SRP) y fija una única fuente de
// verdad para unidades (dBZ, mm/h) usada por flujo, advección y métricas.

import 'dart:math' as math;
import 'dart:typed_data';

/// Campo atmosférico regular en coordenadas de píxel.
class AtmosphereGrid {
  AtmosphereGrid({
    required this.width,
    required this.height,
    required this.values,
    this.valid = true,
  }) : assert(width > 0 && height > 0, 'La malla necesita dimensiones'),
       assert(
         values.length == width * height,
         'values debe tener width*height elementos',
       );

  /// Crea una malla vacía (sin lluvia) del tamaño indicado.
  factory AtmosphereGrid.empty(int width, int height) => AtmosphereGrid(
    width: width,
    height: height,
    values: Float64List(width * height),
    valid: false,
  );

  final int width;
  final int height;

  /// Valores por fila: `values[y * width + x]`.
  final Float64List values;

  /// `false` cuando la fuente no entregó una observación real (sin dato).
  final bool valid;

  double at(int x, int y) => values[y * width + x];

  void set(int x, int y, double value) => values[y * width + x] = value;

  /// Muestreo bilineal con borde recortado; [outside] define qué vale fuera.
  double sample(double x, double y, {double outside = 0}) {
    if (x < 0 || y < 0 || x > width - 1 || y > height - 1) return outside;
    final x0 = x.floor();
    final y0 = y.floor();
    final x1 = x0 + 1 < width ? x0 + 1 : x0;
    final y1 = y0 + 1 < height ? y0 + 1 : y0;
    final fx = x - x0;
    final fy = y - y0;
    final top = at(x0, y0) * (1 - fx) + at(x1, y0) * fx;
    final bottom = at(x0, y1) * (1 - fx) + at(x1, y1) * fx;
    return top * (1 - fy) + bottom * fy;
  }

  double get sum {
    var total = 0.0;
    for (final value in values) {
      total += value;
    }
    return total;
  }

  double get mean => sum / values.length;

  double get maxValue {
    var best = double.negativeInfinity;
    for (final value in values) {
      if (value > best) best = value;
    }
    return best;
  }

  /// Fracción del dominio por encima de [threshold] (0..1).
  double fractionAbove(double threshold) {
    if (values.isEmpty) return 0;
    var count = 0;
    for (final value in values) {
      if (value >= threshold) count++;
    }
    return count / values.length;
  }

  /// Copia inmutable de los valores para no exponer el búfer interno.
  AtmosphereGrid copy() => AtmosphereGrid(
    width: width,
    height: height,
    values: Float64List.fromList(values),
    valid: valid,
  );
}

/// Conversiones estándar radar ↔ lluvia (Marshall–Palmer por defecto).
abstract final class RadarRainRelation {
  /// Z = a·R^b con a=200, b=1.6 (Marshall–Palmer, lluvia estratiforme).
  static const double defaultA = 200;
  static const double defaultB = 1.6;

  /// Reflectividad (dBZ) a intensidad de lluvia (mm/h).
  static double dbzToRainRate(
    double dbz, {
    double a = defaultA,
    double b = defaultB,
  }) {
    if (!dbz.isFinite) return 0;
    final linearZ = _pow10(dbz / 10);
    final rate = _pow(linearZ / a, 1 / b);
    return rate.isFinite && rate > 0 ? rate : 0;
  }

  /// Intensidad de lluvia (mm/h) a reflectividad (dBZ).
  static double rainRateToDbz(
    double rainRate, {
    double a = defaultA,
    double b = defaultB,
  }) {
    if (!rainRate.isFinite || rainRate <= 0) return double.negativeInfinity;
    final linearZ = a * _pow(rainRate, b);
    return 10 * _log10(linearZ);
  }

  /// Convierte una malla completa de dBZ a mm/h con la misma relación.
  static AtmosphereGrid rainRateGrid(
    AtmosphereGrid dbz, {
    double a = defaultA,
    double b = defaultB,
  }) {
    final out = Float64List(dbz.values.length);
    for (var i = 0; i < out.length; i++) {
      out[i] = dbzToRainRate(dbz.values[i], a: a, b: b);
    }
    return AtmosphereGrid(
      width: dbz.width,
      height: dbz.height,
      values: out,
      valid: dbz.valid,
    );
  }

  static double _pow10(double exponent) => math.pow(10, exponent).toDouble();
  static double _pow(double base, double exponent) =>
      base <= 0 ? 0 : math.pow(base, exponent).toDouble();
  static double _log10(double value) =>
      value <= 0 ? double.negativeInfinity : math.log(value) / math.ln10;
}
