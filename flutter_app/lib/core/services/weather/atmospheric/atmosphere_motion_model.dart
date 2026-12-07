// atmosphere_motion_model.dart — Campo de movimiento atmosférico estimado.
//
// QUÉ HACE: Contiene (u, v) por píxel y métricas derivadas.
// CÓMO FUNCIONA: Dos `Float64List` del tamaño de la malla del radar.
// POR QUÉ EXISTE: Separar el dato del estimador mantiene ambos archivos bajo
// el límite de tamaño y permite reutilizar el campo en advección y UI.

import 'dart:math' as math;
import 'dart:typed_data';

/// Campo de movimiento estimado, expresado en píxeles por intervalo de cuadro.
class AtmosphereMotion {
  AtmosphereMotion({
    required this.width,
    required this.height,
    required Float64List uValues,
    required Float64List vValues,
    required this.confidence,
  }) : assert(
         uValues.length == width * height && vValues.length == width * height,
       ),
       u = uValues,
       v = vValues;

  final int width;
  final int height;
  final Float64List u;
  final Float64List v;

  /// Fracción de bloques con movimiento detectado (0..1); 0 = escena estática.
  final double confidence;

  double uAt(int x, int y) => u[y * width + x];
  double vAt(int x, int y) => v[y * width + x];

  double speedAt(int x, int y) =>
      math.sqrt(uAt(x, y) * uAt(x, y) + vAt(x, y) * vAt(x, y));

  /// Velocidad media del campo (píxeles por cuadro).
  double get meanSpeed {
    var total = 0.0;
    for (var i = 0; i < u.length; i++) {
      total += math.sqrt(u[i] * u[i] + v[i] * v[i]);
    }
    return u.isEmpty ? 0 : total / u.length;
  }
}
