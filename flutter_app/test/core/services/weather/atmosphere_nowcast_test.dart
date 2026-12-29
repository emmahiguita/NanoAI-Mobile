// atmosphere_nowcast_test.dart — Pruebas deterministas del motor atmosférico y radar runner.
//
// QUÉ HACE: Verifica advección semi-Lagrangiana, conservación de masa, estimación de movimiento
// SAD, rumbo geográfico (+x Este, -y Norte), métricas AMS/ECMWF (POD/FAR/CSI/FSS/MAE/RMSE) y
// la relación Marshall–Palmer Z–R en Dart puro sin depender de red.
// CÓMO FUNCIONA: Construye celdas sintéticas desplazadas en mallas `AtmosphereGrid` y compara
// el pronóstico por advección contra persistencia.
// POR QUÉ EXISTE: Asegura que el motor físico conectado a `SiataLiveClient` funciona con rigor.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/weather/atmospheric/atmosphere_grid.dart';
import 'package:nanoai/core/services/weather/atmospheric/atmosphere_metrics.dart';
import 'package:nanoai/core/services/weather/atmospheric/atmosphere_nowcast.dart';
import 'package:nanoai/core/services/weather/atmospheric/atmosphere_radar_runner.dart';

AtmosphereGrid _blob(int w, int h, double cx, double cy) {
  final values = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final dx = x - cx;
      final dy = y - cy;
      final d2 = dx * dx + dy * dy;
      if (d2 <= 16.0) {
        values[y * w + x] = (1.0 - d2 / 20.0).clamp(0.0, 1.0);
      }
    }
  }
  return AtmosphereGrid(width: w, height: h, values: values);
}

void main() {
  test('RadarRainRelation ida y vuelta Marshall-Palmer es consistente', () {
    final rain = RadarRainRelation.dbzToRainRate(40.0);
    expect(rain, greaterThan(10.0));
    expect(RadarRainRelation.rainRateToDbz(rain), closeTo(40.0, 1e-6));
    expect(RadarRainRelation.dbzToRainRate(double.nan), 0.0);
  });

  test('AtmosphereNowcastEngine detecta desplazamiento al Este y supera persistencia', () {
    final t0 = _blob(32, 32, 10, 16);
    final t1 = _blob(32, 32, 13, 16);
    final t2 = _blob(32, 32, 16, 16);

    const engine = AtmosphereNowcastEngine();
    final nowcast = engine.run(
      history: [t0, t1],
      config: const AtmosphereNowcastConfig(steps: 1, threshold: 0.25, conserveMass: true),
      issuedAt: DateTime.utc(2026, 12, 29, 12, 0),
    );

    final forecast = nowcast.last!;
    expect(forecast.sum, closeTo(t1.sum, 0.25));
    expect(nowcast.motion.confidence, greaterThan(0.0));

    final advectedRmse = AtmosphereSkill.rmse(forecast, t2);
    final persistenceRmse = AtmosphereSkill.rmse(t1, t2);
    expect(advectedRmse, lessThan(persistenceRmse));

    final fss = AtmosphereSkill.fss(forecast, t2, 0.25, window: 5);
    expect(fss, greaterThan(0.5));
  });

  test('AtmosphereRadarRunner resume movimiento hacia el Este con flags honestos', () {
    final t0 = _blob(32, 32, 10, 16);
    final t1 = _blob(32, 32, 13, 16);
    final summary = AtmosphereRadarRunner.analyzeGrids([t0, t1], steps: 2);

    expect(summary.frameCount, 2);
    expect(summary.speedPxPerFrame, greaterThan(0.0));
    expect(summary.toCardinal, 'Oriente');
    expect(summary.toJson()['calibratedDbz'], isFalse);
  });

  test('AtmosphereRadarRunner devuelve null cuando hay menos de dos cuadros', () async {
    expect(await AtmosphereRadarRunner.analyzeStatus(null), isNull);
  });

  test('ContingencyTable y metricas exactas para coincidencia perfecta', () {
    final g = _blob(16, 16, 8, 8);
    final table = AtmosphereSkill.contingency(g, g, 0.2);
    expect(table.pod, 1.0);
    expect(table.far, 0.0);
    expect(table.csi, 1.0);
    expect(AtmosphereSkill.iou(g, g, 0.2), 1.0);
    expect(AtmosphereSkill.mae(g, g), 0.0);
  });
}
